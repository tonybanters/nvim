vim.lsp.config('*', {
    root_markers = { '.git' },
})

vim.diagnostic.config({
    virtual_text  = true,
    severity_sort = true,
    float         = {
        style  = 'minimal',
        border = 'rounded',
        source = 'if_many',
        header = '',
        prefix = '',
    },
    signs         = {
        text = {
            [vim.diagnostic.severity.ERROR] = '✘',
            [vim.diagnostic.severity.WARN]  = '▲',
            [vim.diagnostic.severity.HINT]  = '⚑',
            [vim.diagnostic.severity.INFO]  = '»',
        },
    },
})

local orig = vim.lsp.util.open_floating_preview
---@diagnostic disable-next-line: duplicate-set-field
function vim.lsp.util.open_floating_preview(contents, syntax, opts, ...)
    opts            = opts or {}
    opts.border     = opts.border or 'rounded'
    opts.max_width  = opts.max_width or 80
    opts.max_height = opts.max_height or 24
    opts.wrap       = opts.wrap ~= false
    return orig(contents, syntax, opts, ...)
end

local function php_view_var(client, fallback, on_extracted)
    local word = vim.fn.expand('<cword>')
    local in_view = vim.api.nvim_buf_get_name(0):find('/views/', 1, true)
    if not in_view or not client.root_dir or not vim.fn.expand('<cWORD>'):find('$' .. word, 1, true) then
        return fallback()
    end
    local params = vim.lsp.util.make_position_params(0, client.offset_encoding)
    client:request('textDocument/definition', params, function(err, result)
        if err or (result and (result.uri or result.targetUri or #result > 0)) then
            return fallback()
        end
        on_extracted(word)
    end, 0)
end

local function show_hits(word, hits)
    if #hits == 0 then
        return vim.notify('Nothing found for $' .. word)
    end
    vim.fn.setqflist({}, ' ', { title = '$' .. word, lines = hits, efm = '%f:%l:%c:%m' })
    if #hits == 1 then
        vim.cmd('cfirst')
    else
        require('telescope.builtin').quickfix()
    end
end

local function rg(pattern, dir)
    local hits = vim.fn.systemlist({ 'rg', '--vimgrep', pattern, dir })
    return vim.v.shell_error == 0 and hits or {}
end

local function php_view_definition(client)
    php_view_var(client, vim.lsp.buf.definition, function(word)
        show_hits(word, rg("'" .. word .. "'\\s*=>", client.root_dir .. '/controllers'))
    end)
end

local function php_view_references(client)
    php_view_var(client, vim.lsp.buf.references, function(word)
        local hits = rg("'" .. word .. "'\\s*=>", client.root_dir .. '/controllers')
        vim.list_extend(hits, rg('\\$' .. word .. '\\b', client.root_dir .. '/views'))
        show_hits(word, hits)
    end)
end

vim.api.nvim_create_autocmd('LspAttach', {
    group = vim.api.nvim_create_augroup('my.lsp', {}),
    callback = function(args)
        local client = assert(vim.lsp.get_client_by_id(args.data.client_id))
        local buf    = args.buf
        local map    = function(mode, lhs, rhs) vim.keymap.set(mode, lhs, rhs, { buffer = buf }) end

        map('n', 'K', vim.lsp.buf.hover)
        map('n', 'gd', vim.lsp.buf.definition)
        map('n', 'gD', vim.lsp.buf.declaration)
        map('n', 'gi', vim.lsp.buf.implementation)
        map('n', 'go', vim.lsp.buf.type_definition)
        map('n', 'gr', vim.lsp.buf.references)
        map('n', 'gs', vim.lsp.buf.signature_help)
        map('n', 'gl', vim.diagnostic.open_float)
        map('n', '<F2>', vim.lsp.buf.rename)
        map({ 'n', 'x' }, '<F3>', function() vim.lsp.buf.format({ async = true }) end)
        map('n', '<F4>', vim.lsp.buf.code_action)

        if client.name == 'phpls' then
            map('n', 'gd', function() php_view_definition(client) end)
            map('n', 'gr', function() php_view_references(client) end)
        end

        if client:supports_method('textDocument/documentHighlight') then
            local highlight_augroup = vim.api.nvim_create_augroup('my.lsp.highlight', { clear = false })
            vim.api.nvim_create_autocmd({ 'CursorHold', 'CursorHoldI' }, {
                buffer = buf,
                group = highlight_augroup,
                callback = vim.lsp.buf.document_highlight,
            })
            vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI' }, {
                buffer = buf,
                group = highlight_augroup,
                callback = vim.lsp.buf.clear_references,
            })
        end

        local excluded_filetypes = { php = true, c = true, cpp = true }
        if not client:supports_method('textDocument/willSaveWaitUntil')
            and client:supports_method('textDocument/formatting')
            and not excluded_filetypes[vim.bo[buf].filetype]
        then
            vim.api.nvim_create_autocmd('BufWritePre', {
                group = vim.api.nvim_create_augroup('my.lsp.format', { clear = false }),
                buffer = buf,
                callback = function()
                    vim.lsp.buf.format({ bufnr = buf, id = client.id, timeout_ms = 1000 })
                end,
            })
        end
    end,
})
local caps = require("cmp_nvim_lsp").default_capabilities()
vim.lsp.config['luals'] = {
    cmd = { 'lua-language-server' },
    filetypes = { 'lua' },
    root_markers = { { '.luarc.json', '.luarc.jsonc' }, '.git' },
    capabilities = caps,
    settings = {
        Lua = {
            runtime = { version = 'LuaJIT' },
            diagnostics = { globals = { 'vim' } },
            workspace = {
                checkThirdParty = false,
                library = vim.list_extend(
                    vim.api.nvim_get_runtime_file('', true),
                    { '/home/tony/repos/oxwm/templates' }
                ),
            },
            telemetry = { enable = false },
        },
    },
}

vim.lsp.config['cssls'] = {
    cmd = { 'vscode-css-language-server', '--stdio' },
    filetypes = { 'css', 'scss', 'less' },
    root_markers = { 'package.json', '.git' },
    capabilities = caps,
    settings = {
        css = { validate = true },
        scss = { validate = true },
        less = { validate = true },
    },
}

local function php_view_diagnostics(err, result, ctx)
    local client = vim.lsp.get_client_by_id(ctx.client_id)
    local root = client and client.root_dir
    if result and root and result.uri:find('/views/', 1, true) then
        local passed = { current_user = true }
        local keys = vim.fn.systemlist({ 'rg', '-o', '--no-filename', '-r', '$1', "'(\\w+)'\\s*=>",
            root .. '/controllers', root .. '/lib/render.php' })
        for _, k in ipairs(keys) do passed[k] = true end
        result.diagnostics = vim.tbl_filter(function(d)
            local name = d.message:match("^Undefined variable '%$([%w_]+)'")
            return not (name and passed[name])
        end, result.diagnostics)
    end
    vim.lsp.diagnostic.on_publish_diagnostics(err, result, ctx)
end

vim.lsp.config['phpls'] = {
    cmd = { 'intelephense', '--stdio' },
    filetypes = { 'php' },
    root_markers = { 'composer.json', '.git', 'justfile' },
    capabilities = caps,
    handlers = { ['textDocument/publishDiagnostics'] = php_view_diagnostics },
    settings = {
        intelephense = {
            files = {
                maxSize = 5000000, -- default 5MB
            },
        },
    },
}

vim.lsp.config['ts_ls'] = {
    cmd = { 'typescript-language-server', '--stdio' },
    filetypes = {
        'javascript', 'javascriptreact', 'javascript.jsx',
        'typescript', 'typescriptreact', 'typescript.tsx',
    },
    root_markers = { 'package.json', 'tsconfig.json', 'jsconfig.json', '.git' },
    capabilities = caps,
    settings = {
        completions = {
            completeFunctionCalls = true,
        },
    },
}

vim.lsp.config['zls'] = {
    cmd = { 'zls' },
    filetypes = { 'zig', 'zir' },
    root_markers = { 'zls.json', 'build.zig', '.git' },
    capabilities = caps,
    settings = {
        zls = {
            enable_build_on_save = true,
            build_on_save_step = "install",
            warn_style = false,
            enable_snippets = true,
        }
    }
}

vim.lsp.config['ols'] = {
    cmd = { 'ols' },
    filetypes = { 'odin' },
    root_markers = { 'ols.json', '.git' },
    init_options = {
        enable_snippets = true,
        enable_procedure_snippet = true,
    },
    capabilities = caps,
}

vim.lsp.config['nixd'] = {
    cmd = { 'nixd' },
    cmd_env = vim.uv.getuid() == 0 and { NIX_REMOTE = 'daemon' } or nil,
    filetypes = { 'nix' },
    root_markers = { 'flake.nix', 'default.nix', '.git' },
    capabilities = caps,
    settings = {
        nixd = {
            formatting = {
                command = { "alejandra" }
            }
        }
    }
}

vim.lsp.config['rust_analyzer'] = {
    cmd = { 'rust-analyzer' },
    filetypes = { 'rust' },
    root_markers = { 'Cargo.toml', 'rust-project.json', '.git' },
    capabilities = caps,
    settings = {
        ['rust-analyzer'] = {
            cargo = { allFeatures = true },
            formatting = {
                command = { "rustfmt" }
            },
        },
    },
}

-- C / C++ via clangd
vim.lsp.config['clangd'] = {
    cmd = {
        'clangd',
        -- '--background-index',
        -- '--clang-tidy',
        -- '--header-insertion=never',
        -- '--completion-style=detailed',
        -- '--query-driver=/nix/store/*-gcc-*/bin/gcc*,/nix/store/*-clang-*/bin/clang*,/run/current-system/sw/bin/cc*',
    },
    filetypes = { 'c', 'cpp', 'objc', 'objcpp' },
    root_markers = { 'compile_commands.json', '.clangd', 'configure.ac', 'Makefile', '.git' },
    capabilities = caps,
    -- init_options = {
    --     fallbackFlags = { '-std=c23' }, -- Default to C23
    -- },
}

vim.lsp.config['c3lsp'] = {
    cmd = {
        'c3lsp',
        '-c3c-path', vim.fn.expand('~/.local/c3/c3c'),
        '-stdlib-path', vim.fn.expand('~/.local/c3/lib'),
    },
    filetypes = { 'c3' },
    root_markers = { 'project.json', '.git' },
    capabilities = caps,
}

vim.lsp.config['serve_d'] = {
    cmd = { 'serve-d' },
    filetypes = { 'd' },
    root_markers = { 'dub.sdl', 'dub.json', '.git' },
    capabilities = caps,
}

vim.lsp.config['jsonls'] = {
    cmd = { 'vscode-json-languageserver', '--stdio' },
    filetypes = { 'json', 'jsonc' },
    root_markers = { 'package.json', '.git', 'config.jsonc' },
    capabilities = caps,
}

vim.lsp.config['hls'] = {
    cmd = { 'haskell-language-server-wrapper', '--lsp' },
    filetypes = { 'haskell', 'lhaskell' },
    root_markers = { 'stack.yaml', 'cabal.project', 'package.yaml', '*.cabal', 'hie.yaml', '.git' },
    capabilities = caps,
    settings = {
        haskell = {
            formattingProvider = 'fourmolu',
            plugin = {
                semanticTokens = { globalOn = false }
            },
        },
    },
}

vim.lsp.config['gopls'] = {
    cmd = { 'gopls' },
    filetypes = { 'go', 'gomod', 'gowork', 'gotmpl' },
    root_markers = { 'go.mod', 'go.work', '.git' },
    capabilities = caps,
    settings = {
        gopls = {
            analyses = {
                unusedparams = false,
                ST1003 = false,
                ST1000 = false,
            },
            staticcheck = true,
        },
    },
}

vim.lsp.config['racket_langserver'] = {
    cmd = { 'racket', '-l', 'racket-langserver' },
    filetypes = { 'racket', 'scheme' },
    root_markers = { 'info.rkt', '.git', 'justfile' },
    capabilities = caps,
}

vim.lsp.config['templ'] = {
    cmd = { 'templ', 'lsp' },
    filetypes = { 'templ' },
    root_markers = { 'go.mod', '.git' },
    capabilities = caps,
}

vim.filetype.add({
    extension = {
        h = 'c',
        c3 = 'c3',
        d = 'd',
        templ = 'templ',
    },
})

---@diagnostic disable-next-line: invisible
for name, _ in pairs(vim.lsp.config._configs) do
    if name ~= '*' then
        vim.lsp.enable(name)
    end
end
