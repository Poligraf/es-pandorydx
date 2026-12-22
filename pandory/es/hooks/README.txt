Hooks: put scripts here (they are plain shell, started with sh).
  onstart.sh   runs before a game starts      args: <system> <rom path>
  onend.sh     runs after the game has ended  args: <system> <rom path> <exit code>
Examples: onend.sh could copy a new screenshot to <card>/movies/<game>.png; onstart.sh could stop the network.
Output goes to es.log.  No file here = nothing happens.
