import sys; sys.dont_write_bytecode = True
sys.path.insert(0, '/opt/pandorydx/ports/retroarch/repo/tools/fba_hacks')
import bd
for n, d in bd.Elf(sys.argv[1]).drivers().items():
    if d['rominfo']: print('%x %s %s %s %d' % (d['rominfo'], n, d['parent'] or '-', d['board'] or '-', d['flags'] & 1))
