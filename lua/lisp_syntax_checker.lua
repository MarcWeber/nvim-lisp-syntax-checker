--- A minimal Lisp syntax checker written in Lua for quick Neovim integration.
--- It specifically looks for unmatched parentheses (balance errors) and reports 
--- the exact file, line, and column where the error was detected.
---
--- Usage: local success, result = require('lisp_syntax_checker').check_file("/path/to/file.lisp")
--- result is either a success string (on true) or a table of quickfix items (on false).

local M = {}

--- Checks a Lisp file for balanced S-expressions, ignoring content within 
--- strings and single-line comments.
--- @param filepath string The path to the Lisp file.
--- @return boolean success True if syntax is balanced, false otherwise.
--- @return table|string result A table of quickfix items on failure, or a success message string on success.
function M.check_file(filepath)
    local file, err = io.open(filepath, "r")
    if not file then
        return false, {{ text = "Error opening file: " .. err, type = 'E' }}
    end

    local balance = 0
    local in_string = false
    local in_block_comment = 0 -- Tracks #|...|# nesting level
    local line_num = 1
    local col_num = 0
    
    local content = file:read("*a")
    file:close()
    
    local last_char_line = line_num
    local last_char_col = col_num

    for i = 1, #content do
        local char = content:sub(i, i)
        col_num = col_num + 1
        
        last_char_line = line_num
        last_char_col = col_num

        -- Handle newlines
        if char == '\n' then
            line_num = line_num + 1
            col_num = 0
            in_string = false
            goto continue
        end

        -- Check for block comments #| ... |#
        if not in_string and content:sub(i, i + 1) == "#|" then
            in_block_comment = in_block_comment + 1
            i = i + 1
            col_num = col_num + 1
            goto continue
        end
        if not in_string and content:sub(i, i + 1) == "|#" then
            if in_block_comment > 0 then
                in_block_comment = in_block_comment - 1
                i = i + 1
                col_num = col_num + 1
                goto continue
            end
        end
        if in_block_comment > 0 then
            goto continue
        end
        
        -- Check for single-line comments ;
        if not in_string and char == ';' then
            local newline_pos = content:find('\n', i, true)
            if newline_pos then
                line_num = line_num + 1
                col_num = 0
                i = newline_pos
            else
                break -- End of file
            end
            goto continue
        end

        -- Toggle string state, handling escaped quotes
        if char == '"' then
            if i > 1 and content:sub(i - 1, i - 1) == '\\' then
                -- Escaped quote, do nothing
            else
                in_string = not in_string
            end
        end

        if in_string then
            goto continue
        end

        -- Core Balance Check
        if char == '(' then
            balance = balance + 1
        elseif char == ')' then
            balance = balance - 1
        end

        -- Immediate syntax error (closing paren without open paren)
        if balance < 0 then
            local qf_entry = {
                filename = filepath,
                lnum = line_num,
                col = col_num,
                text = "Syntax Error: Unmatched ')'",
                type = 'E'
            }
            return false, { qf_entry }
        end

        ::continue::
    end

    -- Final balance check
    if balance > 0 then
        local qf_entry = {
            filename = filepath,
            -- Point to the last character of the file where the imbalance was detected
            lnum = last_char_line,
            col = last_char_col,
            text = string.format("Syntax Error: %d unmatched '(' at EOF", balance),
            type = 'E'
        }
        return false, { qf_entry }
    elseif balance < 0 then
        -- This case should have been caught inside the loop, but for safety
        return false, {{ text = "Internal Error: Negative balance at EOF.", type = 'E' }}
    end
    
    return true, "Syntax Check OK."
end

return M
