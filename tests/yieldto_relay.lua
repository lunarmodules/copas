-- Tests Copas's integration with https://github.com/Tieske/yieldto.lua:
-- a coroutine nested inside a Copas task (via a plain, yieldto-unaware
-- `coroutine.resume`, with no awareness of Copas or yieldto at all) must
-- still be able to call Copas's own blocking primitives (`copas.sleep`,
-- `copas.pause`, socket reads, ...) and have them reach Copas's real
-- dispatcher, not just the nearest `coroutine.resume` call above it.
--
-- `yieldto` isn't on the public LuaRocks index yet, so unlike this repo's
-- other optional-dependency tests (the ssl-dependent tls ones), this one
-- skips rather than fails when it isn't installed, so CI and `make test`
-- stay green without it. Install it to actually exercise the relay path.

-- make sure we are pointing to the local copas first
package.path = string.format("../src/?.lua;%s", package.path)

if not pcall(require, "yieldto") then
  print("skipping: 'yieldto' is not installed")
  os.exit(0)
end

local copas = require("copas")

local tests = {}


tests.nested_coroutine_reaches_sleep = function()
  -- a task creates a nested coroutine and resumes it directly (plain
  -- `coroutine.resume`, no yieldto-awareness); the nested coroutine calls
  -- `copas.sleep`, which must reach Copas's real dispatcher and get a
  -- normal, correctly threaded-back return, not Copas's "coroutine.yield
  -- was called without a resume first" error.
  local done = false

  copas.loop(function()
    local nested = coroutine.create(function()
      copas.sleep(0.2)
      return "nested done"
    end)

    local ok, res = coroutine.resume(nested)
    assert(ok, "resume of nested coroutine failed: " .. tostring(res))
    assert(res == "nested done", "expected 'nested done', got: " .. tostring(res))
    assert(coroutine.status(nested) == "dead", "expected nested coroutine to have finished")
    done = true
  end)

  assert(done, "test task did not complete")
end


tests.deep_nesting_round_trip = function()
  -- mirrors yieldto.lua's own H -> P -> Q integration test: task H resumes
  -- P resumes Q (both plain resumes), Q calls `copas.sleep`. H's own
  -- `coroutine.resume(P)` must only return once P's whole body (itself
  -- waiting on Q) actually finishes, with the real return value intact.
  local done = false

  copas.loop(function() -- task H
    local co_Q
    local co_P = coroutine.create(function()
      co_Q = coroutine.create(function()
        copas.sleep(0.2)
        return "Q done"
      end)
      local ok, res = coroutine.resume(co_Q)
      assert(ok, "resume of Q failed: " .. tostring(res))
      assert(res == "Q done", "expected 'Q done', got: " .. tostring(res))
      return "P done"
    end)

    local ok, res = coroutine.resume(co_P)
    assert(ok, "resume of P failed: " .. tostring(res))
    assert(res == "P done", "expected 'P done', got: " .. tostring(res))
    assert(coroutine.status(co_P) == "dead", "expected P to have finished")
    assert(coroutine.status(co_Q) == "dead", "expected Q to have finished")
    done = true
  end)

  assert(done, "test task did not complete")
end


tests.dispatch_target_survives_reentrant_doTick = function()
  -- the actual point of this plan: `_doTick` is re-entrant. Task A, while
  -- being ticked by Copas's real dispatcher, calls `copas.addthread()` to
  -- spawn a sibling -- which synchronously ticks once, triggering a nested
  -- `_doTick` call that momentarily (and, without the fix, permanently for
  -- the rest of A's own tick) overwrites the dispatch target to be A
  -- itself. Immediately after that call returns, A resumes a nested
  -- coroutine B directly, and B calls `copas.pause()`. Without saving and
  -- restoring the dispatch target around the nested `_doTick`'s resume
  -- call, B's pause would be delivered one level too early, landing as
  -- the return value of A's own `coroutine.resume(B)` call -- which A
  -- never expects and can't make sense of.
  local done = false
  local sibling_ran = false

  copas.loop(function() -- task A
    copas.addthread(function()
      sibling_ran = true
    end)

    local b = coroutine.create(function()
      copas.pause()
      return "B done"
    end)

    local ok, res = coroutine.resume(b)
    assert(ok, "resume of B failed: " .. tostring(res))
    assert(res == "B done", "expected 'B done', got: " .. tostring(res))
    assert(coroutine.status(b) == "dead", "expected B to have finished")
    done = true
  end)

  assert(sibling_ran, "sibling thread spawned via addthread() never ran")
  assert(done, "test task did not complete")
end


-- test "framework", same pattern as tests/errhandlers.lua
for name, test in pairs(tests) do
  -- reload copas, to clear dispatcher state left over between tests
  package.loaded.copas = nil
  copas = require "copas"

  print("testing: " .. tostring(name))
  local status, err = pcall(test)
  if not status then
    error(err)
  end
end

print("[✓] all tests completed successfully")
