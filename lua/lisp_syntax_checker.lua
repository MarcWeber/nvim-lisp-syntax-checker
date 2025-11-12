--- A minimal Lisp syntax checker written in Lua for quick Neovim integration.
--- CORRECTED to properly handle multi-line strings and escaped quotes.
--- UPDATED to add a quickfix entry for the *start* of an unclosed string.
--- FIXED: Corrected line-numbering logic for single-line comments.
---
--- Usage: local success, result = require('lisp_syntax_checker').check_file("/path/to/file.lisp")

local M = {}

--- Checks a Lisp file for balanced S-expressions.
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

    -- Variables to track the start of a string
    local string_start_line = 0
    local string_start_col = 0

    local content = file:read("*a")
    file:close()
    
    local last_char_line = 1 -- Initialize for EOF check
    local last_char_col = 0

    local i = 1
    while i <= #content do

        local char = content:sub(i, i)
        col_num = col_num + 1

        last_char_line = line_num
        last_char_col = col_num

        -- Handle newlines and reset column count
        if char == '\n' then
            line_num = line_num + 1
            col_num = 0
            goto continue
        end

        -- --- STATE 1: Inside String ---
        if in_string then
            -- Check for escaped quote: \"
            if char == '\\' then
                i = i + 1 -- Consume the quote as well
                col_num = col_num + 1
            -- Check for closing quote: "
            elseif char == '"' then
                in_string = false
                -- Reset string start trackers
                string_start_line = 0
                string_start_col = 0
            end
            goto continue
        end

        -- --- STATE 2: Outside String (Normal Parsing) ---

        -- Check for block comments #| ... |#
        if content:sub(i, i + 1) == "#|" then
            in_block_comment = in_block_comment + 1
            i = i + 1 -- Skip the '|'
            col_num = col_num + 1
            goto continue
        end
        if content:sub(i, i + 1) == "|#" then
            if in_block_comment > 0 then
                in_block_comment = in_block_comment - 1
                i = i + 1 -- Skip the '#'
                col_num = col_num + 1
                goto continue
            end
        end
        if in_block_comment > 0 then
            goto continue
        end
        
        -- Check for single-line comments ;
        if char == ';' then
            local newline_pos = content:find('\n', i, true)
            if newline_pos then
                -- We jump i to just *before* the newline.
                -- The main loop's `if char == '\n'` handler
                -- will correctly increment line_num and reset col_num.
                i = newline_pos - 1 -- -1 because the loop increments i
            else
                break -- End of file
            end
            goto continue
        end

        -- Check for starting quote: "
        if char == '"' then
            in_string = true
            -- Store the starting position of the string
            string_start_line = line_num
            string_start_col = col_num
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
        i = i + 1
    end

    -- --- Final Checks ---
    if in_string then
        -- Error for where the problem is detected (EOF)
        local qf_eof = {
            filename = filepath,
            lnum = last_char_line,
            col = last_char_col,
            text = "Syntax Error: Unclosed multi-line string DETECTED at EOF.",
            type = 'E'
        }
        -- Warning for where the problematic string started
        local qf_start = {
            filename = filepath,
            lnum = string_start_line,
            col = string_start_col,
            text = "Syntax Error: Unclosed string STARTING here.",
            type = 'W' -- 'W' for Warning, as the primary error is the unclosed state
        }
        return false, { qf_eof, qf_start } -- Return both entries
    end

    if balance > 0 then
        local qf_entry = {
            filename = filepath,
            lnum = last_char_line,
            col = last_char_col,
            text = string.format("Syntax Error: %d unmatched '(' at EOF", balance),
            type = 'E'
        }
        return false, { qf_entry }
    end
    
    return true, "Syntax Check OK."
end

return M
