-- Hot exit: unsaved edits are stashed outside the file, so :qa!, closing the
-- terminal or a crash doesn't lose them. Reopening the file (or restoring its
-- session) puts them back as one undoable change; `u` returns to the disk copy.
do
  local dir = vim.fn.stdpath("state") .. "/hot-exit"
  vim.fn.mkdir(dir, "p")

  local group = vim.api.nvim_create_augroup("hot_exit", {})
  local timers = {}

  local function stash_path(buf)
    if vim.bo[buf].buftype ~= "" or vim.bo[buf].binary then
      return nil
    end
    local name = vim.api.nvim_buf_get_name(buf)
    if name == "" then
      return nil
    end
    return dir .. "/" .. name:gsub("%%", "%%25"):gsub("/", "%%2F")
  end

  local function save(buf)
    -- An unloaded buffer still owns its stash: it may be listed by a session but never
    -- opened, or nvim is dying from a signal and has already dropped the text.
    if not vim.api.nvim_buf_is_loaded(buf) then
      return
    end
    local path = stash_path(buf)
    if not path then
      return
    end
    if vim.bo[buf].modified then
      vim.fn.writefile(vim.api.nvim_buf_get_lines(buf, 0, -1, false), path)
    else
      os.remove(path)
    end
  end

  local function save_all()
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
      save(buf)
    end
  end

  -- Closing the terminal kills nvim before it can read its buffers, so the stash
  -- has to already be current by then.
  vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
    group = group,
    callback = function(args)
      local buf = args.buf
      timers[buf] = timers[buf] or vim.uv.new_timer()
      timers[buf]:start(500, 0, vim.schedule_wrap(function()
        if vim.api.nvim_buf_is_valid(buf) then
          save(buf)
        end
      end))
    end,
  })

  vim.api.nvim_create_autocmd({ "BufWritePost", "BufLeave", "InsertLeave" }, {
    group = group,
    callback = function(args)
      save(args.buf)
    end,
  })

  vim.api.nvim_create_autocmd({ "FocusLost", "VimSuspend", "VimLeavePre" }, {
    group = group,
    callback = save_all,
  })

  vim.api.nvim_create_autocmd("BufWipeout", {
    group = group,
    callback = function(args)
      if timers[args.buf] then
        timers[args.buf]:close()
        timers[args.buf] = nil
      end
    end,
  })

  vim.api.nvim_create_autocmd("BufReadPost", {
    group = group,
    callback = function(args)
      local buf = args.buf
      -- Only the first read restores; a later one is :e! discarding the changes
      if vim.b[buf].hot_exit_checked then
        save(buf)
        return
      end
      vim.b[buf].hot_exit_checked = true

      local path = stash_path(buf)
      if not path or vim.fn.filereadable(path) == 0 then
        return
      end

      -- Deferred: nvim marks the buffer unmodified once its read autocmds are done
      vim.schedule(function()
        if not vim.api.nvim_buf_is_loaded(buf) then
          return
        end
        local lines = vim.fn.readfile(path)
        if vim.deep_equal(lines, vim.api.nvim_buf_get_lines(buf, 0, -1, false)) then
          os.remove(path)
          return
        end

        local name = vim.api.nvim_buf_get_name(buf)
        local changed_on_disk = vim.fn.getftime(name) > vim.fn.getftime(path)
        vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
        vim.notify(
          ("Restored unsaved changes to %s%s (u to undo)"):format(
            vim.fn.fnamemodify(name, ":~:."),
            changed_on_disk and "; the file has changed on disk since" or ""
          ),
          changed_on_disk and vim.log.levels.WARN or vim.log.levels.INFO
        )
      end)
    end,
  })
end
