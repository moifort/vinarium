// Preloaded by scripts/e2e.sh into the dev server, never part of a build. Nitro's dev server hands each
// request to its worker over connections it keeps open, and Node closes those after five seconds of
// rest: a request sent on one as it closes is lost, and the app is told 503. A flow rests about that
// long before a tap. The connections now stay open for as long as the run.
const { Server } = require('node:http')

const { listen } = Server.prototype
Server.prototype.listen = function (...args) {
  this.keepAliveTimeout = 0
  return listen.apply(this, args)
}
