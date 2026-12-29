local package_name = "copas"
local package_version = "cvs"
local rockspec_revision = "6"
local github_account_name = "lunarmodules"
local github_repo_name = package_name


package = package_name
version = package_version.."-"..rockspec_revision
source = {
  url = "git+https://github.com/"..github_account_name.."/"..github_repo_name..".git",
  branch = (package_version == "cvs") and "master" or nil,
  tag = (package_version ~= "cvs") and package_version or nil,
}
description = {
   summary = "Coroutine Oriented Portable Asynchronous Services",
   detailed = [[
      Copas is a dispatcher based on coroutines that can be used by
      TCP/IP servers. It uses LuaSocket as the interface with the
      TCP/IP stack. A server registered with Copas should provide a
      handler for requests and use Copas socket functions to send
      the response. Copas loops through requests and invokes the
      corresponding handlers. For a full implementation of a Copas
      HTTP server you can refer to Xavante as an example.
   ]],
   license = "MIT/X11",
   homepage = "https://github.com/"..github_account_name.."/"..github_repo_name,
}
dependencies = {
   "lua >= 5.1, < 5.6",
   "luasocket ~> 3",
   "coxpcall >= 1.14",
   "binaryheap >= 0.4",
   "timerwheel ~> 1",
}
build = {
   type = "builtin",
   install = {
      bin = {
          copas = "bin/copas.lua",
      }
   },
   modules = {
      ["copas"] = "src/copas.lua",
      ["copas.http"] = "src/copas/http.lua",
      ["copas.ftp"] = "src/copas/ftp.lua",
      ["copas.smtp"] = "src/copas/smtp.lua",
      ["copas.timer"] = "src/copas/timer.lua",
      ["copas.lock"] = "src/copas/lock.lua",
      ["copas.semaphore"] = "src/copas/semaphore.lua",
      ["copas.future"] = "src/copas/future.lua",
      ["copas.queue"] = "src/copas/queue.lua",
   },
   copy_directories = {
      "docs",
      "examples",
   },
}
