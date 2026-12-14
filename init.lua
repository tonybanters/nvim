vim.diagnostic.enable(true)
vim.o.errorformat = [[%-G%f:%l:%c: note: %m,%f:%l:%c: %t%*[^:]: %m,%-G%.%#]]
require("config.options")
require("config.keybinds")
require("manage").setup()
