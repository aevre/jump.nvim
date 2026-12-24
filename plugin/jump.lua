if vim.g.loaded_jump_nvim then
	return
end
vim.g.loaded_jump_nvim = true
vim.api.nvim_create_user_command("JumpSearch", function()
	require("jump").search()
end, {})
vim.api.nvim_create_user_command("JumpWord", function()
	require("jump").word()
end, {})
vim.api.nvim_create_user_command("JumpLine", function()
	require("jump").line()
end, {})
