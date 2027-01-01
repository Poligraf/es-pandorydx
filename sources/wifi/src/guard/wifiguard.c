// SPDX-License-Identifier: GPL-2.0
/* wifiguard: a small firewall for Wi-Fi interfaces, for the box's kernel 4.4.159, which was built without one (no NETFILTER).
 * It hooks itself into every Wi-Fi interface when the interface appears, before it can be switched on, and looks at each packet before the
 * kernel's own network code does. Let through: the login (EAPOL), ARP, the router's DHCP answers, TCP packets of connections the box itself
 * has opened, UDP answers from exactly the address and port a program on the box has sent to within the last minute, and four kinds of ICMP. All else is dropped without an answer: new connections, fragments,
 * IP options, IPv6, IPsec, VLAN and anything unknown. An interface that cannot be guarded is not allowed to appear.
 * Two doors can be opened by root while they are needed, both only for computers in the box's own network: RetroArch's netplay and the shared card. */
#include <linux/module.h>
#include <linux/version.h>
#include <linux/netdevice.h>
#include <linux/etherdevice.h>
#include <linux/rtnetlink.h>
#include <linux/if_vlan.h>
#include <linux/if_arp.h>
#include <linux/inetdevice.h>
#include <linux/icmp.h>
#include <linux/ip.h>
#include <linux/spinlock.h>
#include <linux/tcp.h>
#include <linux/udp.h>
#include <net/inet_hashtables.h>
#include <net/tcp.h>
#include <net/udp.h>

static unsigned int guarded, dropped, passed;
module_param(guarded, uint, 0444);
MODULE_PARM_DESC(guarded, "Wi-Fi interfaces that are guarded now");
module_param(dropped, uint, 0444);
module_param(passed, uint, 0444);
#define NETPLAY 1		/* TCP and UDP 55435: a RetroArch game other players at home may find and join */
#define SHARE 2			/* TCP 445: the card as a network folder */
static unsigned int doors;
module_param(doors, uint, 0600);
MODULE_PARM_DESC(doors, "opened for the own network: 1 = RetroArch netplay, 2 = network folder (sum)");

#if LINUX_VERSION_CODE >= KERNEL_VERSION(6, 1, 0)	/* only the test kernel */
#define ESTABLISHED(net, s, sp, d, dp, dif) __inet_lookup_established(net, s, sp, d, dp, dif, 0)
#else
#define ESTABLISHED(net, s, sp, d, dp, dif) __inet_lookup_established(net, &tcp_hashinfo, s, sp, d, dp, dif)
#endif

/* is this address in the same network as the box, and the packet meant for the box? Called under rcu_read_lock */
static bool near(struct net_device *dev, const struct iphdr *ip, bool all)
{
	struct in_device *in = __in_dev_get_rcu(dev);
	const struct in_ifaddr *a;

	if (!in)
		return false;
	for (a = rcu_dereference(in->ifa_list); a; a = rcu_dereference(a->ifa_next))
		if (a->ifa_mask && inet_ifa_match(ip->saddr, a) && ip->saddr != a->ifa_local && ip->saddr != (a->ifa_address | ~a->ifa_mask) &&
		    (ip->daddr == a->ifa_local || (all && (ipv4_is_lbcast(ip->daddr) || ip->daddr == (a->ifa_address | ~a->ifa_mask)))))
			return true;
	return false;
}

static bool door_open(__be16 port)
{
	return ((doors & NETPLAY) && port == htons(55435)) || ((doors & SHARE) && port == htons(445));
}

static bool tcp_ok(struct net_device *dev, const struct iphdr *ip, const struct tcphdr *t, unsigned int room)
{
	const u8 *o = (const u8 *)(t + 1);
	unsigned int hl = t->doff * 4, i = 0;
	struct sock *sk;
	bool new = t->syn && !t->ack && !t->fin && !t->rst && door_open(t->dest) && near(dev, ip, false);

	if (hl < sizeof(*t) || hl > room || (t->syn && !t->ack && !new) || (t->syn && t->fin))
		return false;
	/* a tiny segment size makes old kernels do endless work (CVE-2019-11478, CVE-2019-11479) */
	hl -= sizeof(*t);
	while (t->syn && i < hl && o[i] != TCPOPT_EOL) {
		if (o[i] == TCPOPT_NOP) {
			i++;
			continue;
		}
		if (i + 1 >= hl || o[i + 1] < 2 || i + o[i + 1] > hl)
			return false;
		if (o[i] == TCPOPT_MSS && (o[i + 1] != TCPOLEN_MSS || (o[i + 2] << 8 | o[i + 3]) < 500))
			return false;
		i += o[i + 1];
	}
	if (new)
		return true;
	sk = ESTABLISHED(dev_net(dev), ip->saddr, t->source, ip->daddr, ntohs(t->dest), dev->ifindex);
	if (!sk)
		return false;
	sock_gen_put(sk);
	return true;
}

/* Who did the box send UDP to? Names, time, and games played over the internet. What goes out is seen by a listener on the interface (the kernel has no
 * hook for it without NETFILTER). Only the box itself can add an entry; a full list forgets the oldest one. */
#define TALKS 64
#define TALK_TIME (60 * HZ)
static struct talk { __be32 addr; __be16 port, mine; unsigned long when; } talks[TALKS];
static DEFINE_SPINLOCK(talks_lock);

static bool talk(__be32 addr, __be16 port, __be16 mine, bool out)
{
	struct talk *t, *old = talks;
	bool found = false;

	spin_lock_bh(&talks_lock);
	for (t = talks; t < talks + TALKS; t++) {
		if (t->addr == addr && t->port == port && t->mine == mine) {
			found = time_before(jiffies, t->when + TALK_TIME);
			old = t;
			break;
		}
		if (old->addr && (!t->addr || time_before(t->when, old->when)))
			old = t;
	}
	if (out) {
		old->addr = addr;
		old->port = port;
		old->mine = mine;
		old->when = jiffies;
	}
	spin_unlock_bh(&talks_lock);
	return found;
}

static int sent(struct sk_buff *skb, struct net_device *dev, struct packet_type *pt, struct net_device *orig)
{
	struct iphdr ib;
	struct udphdr ub;
	const struct iphdr *ip;
	const struct udphdr *u;
	int at = skb_network_offset(skb);

	if (skb->pkt_type == PACKET_OUTGOING && skb->protocol == htons(ETH_P_IP)) {
		ip = skb_header_pointer(skb, at, sizeof(ib), &ib);
		if (ip && ip->version == 4 && ip->ihl >= 5 && ip->protocol == IPPROTO_UDP && !(ip->frag_off & htons(IP_OFFSET)) &&
		    ip->daddr && !ipv4_is_multicast(ip->daddr) && !ipv4_is_lbcast(ip->daddr)) {
			u = skb_header_pointer(skb, at + ip->ihl * 4, sizeof(ub), &ub);
			if (u)
				talk(ip->daddr, u->dest, u->source, true);
		}
	}
	kfree_skb(skb);
	return 0;
}

static bool ip_ok(struct sk_buff *skb)
{
	const struct iphdr *ip;
	unsigned int len, room;

	if (!pskb_may_pull(skb, sizeof(*ip)))
		return false;
	ip = (const struct iphdr *)skb->data;
	len = ntohs(ip->tot_len);
	if (ip->version != 4 || ip->ihl != 5 || len < sizeof(*ip) || len > skb->len || (ip->frag_off & htons(IP_MF | IP_OFFSET)))
		return false;
	if (ipv4_is_multicast(ip->saddr) || ipv4_is_lbcast(ip->saddr) || ipv4_is_loopback(ip->saddr) || ipv4_is_zeronet(ip->saddr) || ipv4_is_loopback(ip->daddr))
		return false;
	room = min_t(unsigned int, len, sizeof(*ip) + 60);	/* the longest TCP header */
	if (!pskb_may_pull(skb, room))
		return false;
	ip = (const struct iphdr *)skb->data;
	room -= sizeof(*ip);

	if (ip->protocol == IPPROTO_UDP) {
		const struct udphdr *u = (const struct udphdr *)(ip + 1);

		if (room < sizeof(*u) || ntohs(u->len) < sizeof(*u) || ntohs(u->len) > len - sizeof(*ip))
			return false;
		if (u->source == htons(67))
			return u->dest == htons(68);	/* DHCP: may come as a broadcast */
		/* "who plays here?", asked of everybody at home, and the answers to the same question of this box */
		if ((doors & NETPLAY) && skb->pkt_type != PACKET_MULTICAST && near(skb->dev, ip, true) &&
		    (u->dest == htons(55435) || (u->source == htons(55435) && skb->pkt_type == PACKET_HOST && ntohs(u->dest) >= 1024)))
			return true;
		return skb->pkt_type == PACKET_HOST && ntohs(u->dest) >= 1024 && talk(ip->saddr, u->source, u->dest, false);
	}
	if (skb->pkt_type != PACKET_HOST)
		return false;
	if (ip->protocol == IPPROTO_TCP)
		return room >= sizeof(struct tcphdr) && tcp_ok(skb->dev, ip, (const struct tcphdr *)(ip + 1), room);
	if (ip->protocol == IPPROTO_ICMP) {
		const struct icmphdr *c = (const struct icmphdr *)(ip + 1);

		if (room < sizeof(*c))
			return false;
		if (c->type == ICMP_DEST_UNREACH)
			return c->code != ICMP_FRAG_NEEDED || ntohs(c->un.frag.mtu) >= 576;
		return c->type == ICMP_ECHOREPLY || c->type == ICMP_TIME_EXCEEDED;
	}
	return false;
}

static bool arp_ok(struct sk_buff *skb)
{
	const struct arphdr *a;

	if (!pskb_may_pull(skb, sizeof(*a) + 2 * (ETH_ALEN + 4)))
		return false;
	a = (const struct arphdr *)skb->data;
	if (a->ar_hrd != htons(ARPHRD_ETHER) || a->ar_pro != htons(ETH_P_IP) || a->ar_hln != ETH_ALEN || a->ar_pln != 4)
		return false;
	/* an answer nobody asked for, sent to all, is how an address is stolen */
	return a->ar_op == htons(ARPOP_REQUEST) || (a->ar_op == htons(ARPOP_REPLY) && skb->pkt_type == PACKET_HOST);
}

static rx_handler_result_t look(struct sk_buff **pskb)
{
	struct sk_buff *skb = skb_share_check(*pskb, GFP_ATOMIC);
	bool ok = false;

	if (!skb)
		return RX_HANDLER_CONSUMED;
	*pskb = skb;
	if (skb->pkt_type != PACKET_OTHERHOST && !skb_vlan_tag_present(skb)) {
		if (skb->protocol == htons(ETH_P_PAE))
			ok = true;
		else if (skb->protocol == htons(ETH_P_ARP))
			ok = arp_ok(skb);
		else if (skb->protocol == htons(ETH_P_IP))
			ok = ip_ok(skb);
	}
	if (ok) {
		passed++;
		return RX_HANDLER_PASS;
	}
	dropped++;
	kfree_skb(skb);
	return RX_HANDLER_CONSUMED;
}

#ifdef WIFIGUARD_TEST
static int off;		/* the control run: shows that the attacks get an answer without the firewall */
module_param(off, int, 0444);
#endif

static bool mine(struct net_device *dev)
{
#ifdef WIFIGUARD_TEST		/* the test's routers live in another network namespace */
	if (off || dev_net(dev) != &init_net)
		return false;
#endif
	return dev->ieee80211_ptr;
}

#define PLACES 8
static struct packet_type ears[PLACES];	/* one for each guarded interface; changed under the rtnl lock */

static int event(struct notifier_block *nb, unsigned long what, void *ptr)
{
	struct net_device *dev = netdev_notifier_info_to_dev(ptr);
	int err, i;

	if (what == NETDEV_REGISTER && mine(dev)) {
		err = netdev_rx_handler_register(dev, look, NULL);
		if (err)
			return notifier_from_errno(err);
		for (i = 0; i < PLACES && ears[i].dev; i++)
			;
		if (i == PLACES) {
			netdev_rx_handler_unregister(dev);
			return notifier_from_errno(-ENOSPC);
		}
		ears[i].type = htons(ETH_P_ALL);
		ears[i].func = sent;
		ears[i].dev = dev;
		dev_add_pack(&ears[i]);
		guarded++;
	} else if (what == NETDEV_UNREGISTER && rtnl_dereference(dev->rx_handler) == look) {
		for (i = 0; i < PLACES; i++)
			if (ears[i].dev == dev) {
				dev_remove_pack(&ears[i]);
				ears[i].dev = NULL;
			}
		netdev_rx_handler_unregister(dev);
		guarded--;
	}
	return NOTIFY_DONE;
}

static struct notifier_block watch = { .notifier_call = event };

/* the kernel reports the interfaces that are there already when a watcher is added, and their end when it is taken away */
static int __init wifiguard_init(void) { return register_netdevice_notifier(&watch); }
static void __exit wifiguard_exit(void) { unregister_netdevice_notifier(&watch); }
module_init(wifiguard_init);
module_exit(wifiguard_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("Firewall for Wi-Fi interfaces of a kernel without one");
