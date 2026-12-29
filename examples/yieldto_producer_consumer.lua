#!/usr/bin/env lua

-- Example showing the yieldto implementation and what problem (nested
-- coroutines) it solves.
--
-- yieldto: https://github.com/Tieske/yieldto.lua
--
-- It works when yieldto is installed, and will display the problem (an error) when it is not.

local copas = require("copas")

local function new_producer(count)
  return coroutine.create(function()
    for i = 1, count do
      coroutine.yield(("line %03d"):format(i))
      -- the pause call below will do an implicit yield to the copas scheduler
      -- but if yieldto in unavailable it will only yield to the consumer below
      -- instead of all the way up to the copas scheduler.
      copas.pause(0.5)
    end
  end)
end


copas.addnamedthread("consumer", function() -- the consumer task
  local producer = new_producer(5)

  while coroutine.status(producer) ~= "dead" do
    local ok, line = coroutine.resume(producer)
    assert(ok, line)
    if line ~= nil then
      -- if "yieldto" is unavailable, we still get the line from the producer
      -- but also the interval number passed to "pause" instead of a string
      assert(type(line) == "string", "expected a string from the producer, got " .. type(line) .. " " .. tostring(line))
      print("consumed: " .. line)
    end
  end

  print("all lines consumed successfully")
end)


copas.loop()
