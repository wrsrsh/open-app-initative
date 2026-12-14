'use strict'

// Only codes chosen here or by a local assertion can enter a report. Node's
// error messages and assert diffs can contain paths, JSON or child output.
class CheckFailure extends Error {}
function check (ok, code) {
  if (!ok) throw new CheckFailure(code)
}
function reason (error) {
  return error instanceof CheckFailure ? error.message : 'unexpected-error'
}

module.exports = { check, reason }
