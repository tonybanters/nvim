local actions = require("telescope.actions")
require("telescope").setup({
    defaults = {
        mappings = {
            i = {
                ["<C-k>"] = actions.move_selection_previous,
                ["<C-j>"] = actions.move_selection_next,
                ["<C-q>"] = actions.smart_send_to_qflist + actions.open_qflist,
            },
        },
    },
})

local builtin = require("telescope.builtin")
vim.keymap.set("n", "<leader>ff", builtin.find_files)
vim.keymap.set("n", "<leader>fo", builtin.oldfiles)
vim.keymap.set("n", "<leader>fq", builtin.quickfix)
vim.keymap.set("n", "<leader>fh", builtin.help_tags, { desc = "Telescope help tags" })
vim.keymap.set("n", "<leader>fm", function()
    local action_set = require("telescope.actions.set")
    local action_state = require("telescope.actions.state")
    local apropos = require("telescope.make_entry").gen_from_apropos({ sections = { "ALL" } })
    builtin.man_pages({
        sections = { "ALL" },
        entry_maker = function(line)
            local entry = apropos(line)
            if entry then
                entry.ordinal = entry.value .. entry.section .. " " .. entry.value .. "(" .. entry.section .. ")"
            end
            return entry
        end,
        attach_mappings = function(prompt_bufnr)
            action_set.select:replace(function()
                local entry = action_state.get_selected_entry()
                if not entry then return end
                actions.close(prompt_bufnr)
                vim.cmd("hide Man " .. entry.section .. " " .. entry.value)
            end)
            return true
        end,
    })
end, { desc = "Telescope man pages" })
vim.keymap.set("n", "<leader>fb", builtin.buffers, { desc = "Telescope buffers" })
vim.keymap.set("n", "<leader>fg", function()
    builtin.grep_string({ search = vim.fn.input("Grep > ") })
end)
vim.keymap.set("n", "<leader>fc", function()
    builtin.grep_string({ search = vim.fn.expand("%:t:r") })
end, { desc = "Find current file" })
vim.keymap.set("n", "<leader>fs", function()
    builtin.grep_string({})
end, { desc = "Find current string" })
vim.keymap.set("n", "<leader>fi", function()
    builtin.find_files({ cwd = "~/.config/nvim/" })
end)
