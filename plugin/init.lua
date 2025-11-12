-- This file should be sourced or required in your Neovim configuration (e.g., init.lua)

-- Require the custom syntax checker module
local lisp_checker = require('lisp_syntax_checker')

local function LispQuickfixCheck()
    local filepath = vim.api.nvim_buf_get_name(0)
    
    -- The Autocmd pattern already filters by extension, but this check ensures 
    -- we only proceed if the buffer is actually saved to a file path.
    if not filepath or filepath == "" then
        return
    end

    -- 1. Run the check
    local success, result = lisp_checker.check_file(filepath)

    -- 2. Handle the results
    if success then
        -- Clear the quickfix list and CLOSE the quickfix window on success
        vim.fn.setqflist({}, 'r', { title = 'Lisp Syntax Check', items = {} })
        vim.cmd('cclose') -- Close the quickfix window
        -- vim.notify(result, vim.log.levels.INFO, { title = "Lisp Syntax" })
    else
        -- Populate the quickfix list with error entries
        -- 'r' replaces the current list
        vim.fn.setqflist({}, 'r', { 
            title = 'Lisp Syntax Errors', 
            items = result -- 'result' is the table of quickfix entries on failure
        })
        -- Open the quickfix window and notify the user
        vim.cmd('copen')
        -- vim.notify('Lisp syntax check failed. See quickfix list.', vim.log.levels.INFO, { title = "Lisp Syntax" })
    end
end

-- Create an Autocmd to run the check after any .lisp or .asd file is written/saved (BufWritePost).
vim.api.nvim_create_autocmd({ 'BufWritePost' }, {
    group = vim.api.nvim_create_augroup('LispSyntaxCheckGroup', { clear = true }),
    pattern = { '*.lisp', '*.asd' },
    callback = LispQuickfixCheck,
})
