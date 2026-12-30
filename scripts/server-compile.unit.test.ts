import { describe, expect, test } from 'bun:test'
import { compileCommand } from './server-compile'

describe('compileCommand', () => {
  test('is the command of the Dockerfile, written elsewhere', async () => {
    const command = compileCommand(await Bun.file('Dockerfile').text(), '/tmp/here')
    expect(command.slice(0, 3)).toEqual(['bun', 'build', 'index.mjs'])
    expect(command).toContain('--compile')
    expect(command).toContain('--keep-names')
    expect(command.slice(-2)).toEqual(['--outfile', '/tmp/here'])
  })

  test('refuses a Dockerfile that compiles nothing, or twice', () => {
    expect(() => compileCommand('FROM scratch', '/x')).toThrow('0 "RUN bun build"')
    const twice = 'RUN bun build a --outfile b\nRUN bun build c --outfile d'
    expect(() => compileCommand(twice, '/x')).toThrow('2 "RUN bun build"')
  })

  test('refuses a command that names no output', () => {
    expect(() => compileCommand('RUN bun build a --compile', '/x')).toThrow('no --outfile')
  })
})
