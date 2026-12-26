NVIM := nvim
ROOT := $(abspath .)

test-legacy:
	$(NVIM) --clean --headless --cmd 'set rtp^=$(ROOT)' -c 'lua local ok, err = xpcall(function() dofile("tests/core_spec.lua"); dofile("tests/session_spec.lua") end, debug.traceback); if not ok then io.stderr:write(err, "\n"); vim.cmd.cquit() end' -c 'qa!'

format:
	stylua lua plugin tests

check:
	luac -p $$(find lua plugin tests test -name '*.lua')
	$(MAKE) test

include ../plugin_test.mk
