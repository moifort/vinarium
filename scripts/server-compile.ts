/** The `bun build` command of the Dockerfile, writing to `outfile`: the check compiles with the very
 *  flags production does, and a flag changed there is a flag checked here. */
export const compileCommand = (dockerfile: string, outfile: string): string[] => {
  const runs = dockerfile
    .replace(/\\\r?\n/g, ' ')
    .split('\n')
    .filter((line) => /^RUN\s+bun build\s/.test(line))
  const [run] = runs
  if (!run || runs.length > 1)
    throw Error(`the Dockerfile has ${runs.length} "RUN bun build", one expected`)
  const command = run.trim().split(/\s+/).slice(1)
  const at = command.indexOf('--outfile')
  if (at === -1 || !command[at + 1])
    throw Error('the "RUN bun build" of the Dockerfile has no --outfile')
  return command.with(at + 1, outfile)
}
