// TEA `update` and `subscriptions`. Model transitions are pure; every side
// effect (engine calls, directory creation) is packaged into `@cmd.Cmd`.

///|
fn start_new_url(
  m : Model,
  raw_url : String,
  raw_dir : String,
  emit : @cmd.Emit[Msg],
) -> (Model, @cmd.Cmd) {
  let url = raw_url.trim().to_owned()
  let dir = normalize_dir(raw_dir)
  if !is_valid_http_url(url) {
    return (
      {
        ..m,
        notice: "Invalid URL: please enter a valid http:// or https:// address",
      },
      @cmd.none,
    )
  }
  let key = m.next_key
  let raw_fname = filename_from_url(url, "download_" + key.to_string() + ".bin")
  let fname = dedup_filename(raw_fname, dir, m.tasks)
  let task = make_queued_task(key, -1, url, fname, dir=dir)
  let tasks = m.tasks.copy()
  tasks.push(task)
  let next = {
    ..m,
    url_input: "",
    dir,
    tasks,
    next_key: key + 1,
    filter: FilterTab::All,
    notice: "Queued " + fname,
  }
  let cmd = @cmd.custom_cmd(fn(sched) {
    let _ = @demos.mkdir_all(dir)
    let slot = dl_start(url, dir, fname)
    sched.add(emit(Msg::TaskStarted(key, slot)))
  })
  (next, cmd)
}

///|
/// Command that tries `dl_resume` once, re-emitting `ResumeAttempt` on busy
/// failure (the engine slot is still unwinding its previous coroutine).
/// `ResumeAttempt` re-checks model state before acting (so a user Pause/Cancel
/// issued in between is never overwritten) and settles to `Paused` on cap
/// exhaustion so rows never get stranded in `Queued` forever.
fn resume_cmd(
  slot : Int32,
  restart : Bool,
  key : Int32,
  attempt : Int32,
  emit : @cmd.Emit[Msg],
) -> @cmd.Cmd {
  @cmd.custom_cmd(fn(sched) {
    let r = dl_resume(slot, restart)
    if r < 0 {
      sched.add(
        @cmd.delay(emit(Msg::ResumeAttempt(key, restart, attempt + 1)), POLL_MS),
      )
    }
  })
}

///|
fn start_resume(
  m : Model,
  key : Int32,
  for_retry : Bool,
  emit : @cmd.Emit[Msg],
) -> (Model, @cmd.Cmd) {
  match find_item(m.tasks, key) {
    None => (m, @cmd.none)
    Some(t) => {
      if t.simulated {
        let tasks = map_item(m.tasks, key, fn(r) {
          {
            ..r,
            status: RowStatus::Downloading,
            err_code: 0,
            http_status: 200,
            speed_bps: SAMPLE_SPEED_BPS,
          }
        })
        return (
          {
            ..m,
            tasks,
            notice: "Resumed preview row " + t.filename + " (simulated)",
          },
          @cmd.none,
        )
      }
      if t.slot < 0 {
        if t.status == RowStatus::Paused {
          // Paused before TaskStarted delivered its slot: the engine slot was
          // never paused, so returning to Queued matches the running engine.
          let tasks = map_item(m.tasks, key, fn(r) {
            { ..r, status: RowStatus::Queued, speed_bps: 0.0 }
          })
          return (
            { ..m, tasks, notice: "Resuming " + t.filename },
            @cmd.none,
          )
        }
        // Failed to allocate an engine slot earlier (e.g. pool full): retry
        // starts a fresh engine task for this row.
        let url = t.url
        let fname = t.filename
        let dir = normalize_dir(t.dir)
        let tasks = map_item(m.tasks, key, fn(r) {
          { ..r, status: RowStatus::Queued, err_code: 0, speed_bps: 0.0 }
        })
        let cmd = @cmd.custom_cmd(fn(sched) {
          let slot = dl_start(url, dir, fname)
          sched.add(emit(Msg::TaskStarted(key, slot)))
        })
        return ({ ..m, tasks, notice: "Retrying " + fname }, cmd)
      }
      let slot = t.slot
      let restart = for_retry && (t.status == RowStatus::Canceled || t.http_status == 416)
      let tasks = map_item(m.tasks, key, fn(r) {
        {
          ..r,
          status: RowStatus::Queued,
          err_code: 0,
          http_status: 0,
          speed_bps: 0.0,
        }
      })
      let m1 = { ..m, tasks, notice: "Resuming " + t.filename, }
      (m1, resume_cmd(slot, restart, key, 0, emit))
    }
  }
}

///|
fn pause_task(m : Model, key : Int32) -> (Model, @cmd.Cmd) {
  match find_item(m.tasks, key) {
    None => (m, @cmd.none)
    Some(t) =>
      if !row_can_pause(t.status) {
        (m, @cmd.none)
      } else {
        let tasks = map_item(m.tasks, key, fn(r) {
          { ..r, status: RowStatus::Paused, speed_bps: 0.0, }
        })
        let m1 = { ..m, tasks, notice: "Paused " + t.filename, }
        if t.simulated || t.slot < 0 {
          (m1, @cmd.none)
        } else {
          let slot = t.slot
          (m1, @cmd.custom_cmd(fn(_sched) { dl_pause(slot) }))
        }
      }
  }
}

///|
fn cancel_task(m : Model, key : Int32) -> (Model, @cmd.Cmd) {
  match find_item(m.tasks, key) {
    None => (m, @cmd.none)
    Some(t) =>
      if is_terminal(t.status) {
        (m, @cmd.none)
      } else {
        let tasks = map_item(m.tasks, key, fn(r) {
          { ..r, status: RowStatus::Canceled, speed_bps: 0.0, }
        })
        let m1 = {
          ..m,
          tasks,
          notice: "Canceled " + t.filename + " (.part removed)",
        }
        if t.simulated || t.slot < 0 {
          (m1, @cmd.none)
        } else {
          let slot = t.slot
          (m1, @cmd.custom_cmd(fn(_sched) { dl_cancel(slot) }))
        }
      }
  }
}

///|
fn remove_task(m : Model, key : Int32) -> (Model, @cmd.Cmd) {
  match find_item(m.tasks, key) {
    None => (m, @cmd.none)
    Some(t) => {
      let tasks : Array[TaskItem] = []
      for r in m.tasks {
        if r.key != key {
          tasks.push(r)
        }
      }
      let next_exp = match m.expanded_key {
        Some(k) => if find_item(tasks, k) is Some(_) { Some(k) } else { None }
        None => None
      }
      let m1 = {
        ..m,
        tasks,
        task_hists: prune_hists_for(m.task_hists, tasks),
        expanded_key: next_exp,
        notice: "Removed " + t.filename + " from list (partials cleaned, completed files kept)",
      }
      if t.simulated || t.slot < 0 {
        (m1, @cmd.none)
      } else {
        let slot = t.slot
        (m1, @cmd.custom_cmd(fn(_sched) { dl_remove(slot) }))
      }
    }
  }
}

///|
/// Pauses every pausable transfer when at least one is running, otherwise
/// resumes every paused transfer. Pure model update plus batched engine cmds.
fn toggle_pause_all(m : Model, emit : @cmd.Emit[Msg]) -> (Model, @cmd.Cmd) {
  let mut any_pausable = false
  for t in m.tasks {
    if row_can_pause(t.status) {
      any_pausable = true
    }
  }
  if any_pausable {
    let slots : Array[Int32] = []
    let mut count = 0
    let tasks = m.tasks.map(fn(t : TaskItem) {
      if row_can_pause(t.status) {
        count = count + 1
        if !t.simulated && t.slot >= 0 {
          slots.push(t.slot)
        }
        { ..t, status: RowStatus::Paused, speed_bps: 0.0 }
      } else {
        t
      }
    })
    let cmd = @cmd.custom_cmd(fn(_sched) {
      for s in slots {
        dl_pause(s)
      }
    })
    (
      { ..m, tasks, notice: "Paused " + count.to_string() + " active transfers" },
      cmd,
    )
  } else {
    let cmds : Array[@cmd.Cmd] = []
    let mut acc = m
    for t in m.tasks {
      if t.status == RowStatus::Paused {
        let (m2, c) = start_resume(acc, t.key, false, emit)
        acc = m2
        cmds.push(c)
      }
    }
    if cmds.is_empty() {
      (m, @cmd.none)
    } else {
      ({ ..acc, notice: "Resumed paused transfers" }, @cmd.batch(cmds))
    }
  }
}

///|
fn poll_cmd(emit : @cmd.Emit[Msg]) -> @cmd.Cmd {
  @cmd.custom_cmd(fn(sched) {
    let snap = dl_snapshot()
    let now_s = @demos.now()
    sched.add(emit(Msg::ApplySnapshot(snap, now_s)))
  })
}

///|
fn has_active_work(tasks : Array[TaskItem]) -> Bool {
  for t in tasks {
    if !t.simulated && row_can_pause(t.status) {
      return true
    }
  }
  false
}

///|
fn update(m : Model, msg : Msg, emit : @cmd.Emit[Msg]) -> (Model, @cmd.Cmd) {
  match msg {
    Msg::UrlInput(s) => ({ ..m, url_input: s, }, @cmd.none)
    Msg::UrlKey(key) =>
      if (key == "Enter" || key == "Return") &&
        !m.url_input.trim().is_empty() {
        start_new_url(m, m.url_input, m.dir, emit)
      } else {
        (m, @cmd.none)
      }
    Msg::AddUrl => start_new_url(m, m.url_input, m.dir, emit)
    Msg::DirInput(s) => ({ ..m, dir: s, }, @cmd.none)
    Msg::LimitInput(s) =>
      match parse_limit_kbps(s) {
        Some(kbps) =>
          (
            { ..m, limit_text: s, },
            @cmd.custom_cmd(fn(_sched) { dl_set_limit_kbps(kbps) }),
          )
        None =>
          (
            {
              ..m,
              limit_text: s,
              notice: "Speed limit must be a number between 0 and 1024 MB/s (0 = unlimited)",
            },
            @cmd.none,
          )
      }
    Msg::TaskStarted(key, slot) =>
      match find_item(m.tasks, key) {
        None =>
          // Row was removed before the engine finished starting it: clean up
          // the orphaned engine slot so it does not download unattended.
          if slot >= 0 {
            (m, @cmd.custom_cmd(fn(_sched) { dl_remove(slot) }))
          } else {
            (m, @cmd.none)
          }
        Some(t) =>
          if t.simulated {
            // A real engine start must never attach to a preview row whose
            // numeric key happens to match after LoadSamples replaced tasks.
            if slot >= 0 {
              (m, @cmd.custom_cmd(fn(_sched) { dl_remove(slot) }))
            } else {
              (m, @cmd.none)
            }
          } else if slot < 0 {
            let tasks = map_item(m.tasks, key, fn(r) {
              {
                ..r,
                slot: -1,
                status: RowStatus::Failed,
                err_code: 2,
                err_detail: 0,
              }
            })
            let notice = "Could not start download (task pool full, max " +
              MAX_ENGINE_SLOTS.to_string() +
              ")"
            ({ ..m, tasks, notice }, @cmd.none)
          } else {
            // Reconcile Pause/Cancel pressed while the row still had slot=-1:
            // apply the deferred action to the real engine slot now.
            let tasks = map_item(m.tasks, key, fn(r) { { ..r, slot, } })
            match t.status {
              RowStatus::Paused =>
                ({ ..m, tasks }, @cmd.custom_cmd(fn(_sched) { dl_pause(slot) }))
              RowStatus::Canceled =>
                ({ ..m, tasks }, @cmd.custom_cmd(fn(_sched) { dl_cancel(slot) }))
              _ => ({ ..m, tasks }, @cmd.none)
            }
          }
      }
    Msg::Pause(key) => pause_task(m, key)
    Msg::Resume(key) => start_resume(m, key, false, emit)
    Msg::Retry(key) => start_resume(m, key, true, emit)
    Msg::ResumeAttempt(key, restart, attempt) =>
      // Only continue a retry if the row is still in the resume-pending state.
      match find_item(m.tasks, key) {
        Some(t) =>
          if !t.simulated && t.slot >= 0 && t.status == RowStatus::Queued {
            if attempt > MAX_RESUME_ATTEMPTS {
              let tasks = map_item(m.tasks, key, fn(r) {
                { ..r, status: RowStatus::Paused, speed_bps: 0.0 }
              })
              (
                {
                  ..m,
                  tasks,
                  notice: "Could not resume " + t.filename + " (engine busy); kept paused",
                },
                @cmd.none,
              )
            } else {
              (m, resume_cmd(t.slot, restart, key, attempt, emit))
            }
          } else {
            (m, @cmd.none)
          }
        None => (m, @cmd.none)
      }
    Msg::Cancel(key) => cancel_task(m, key)
    Msg::Remove(key) => remove_task(m, key)
    Msg::ClearCompleted => {
      let keep : Array[TaskItem] = []
      let slots : Array[Int32] = []
      for t in m.tasks {
        if t.status == RowStatus::Completed {
          if !t.simulated && t.slot >= 0 {
            slots.push(t.slot)
          }
        } else {
          keep.push(t)
        }
      }
      let n = m.tasks.length() - keep.length()
      let cmd = @cmd.custom_cmd(fn(_sched) {
        for s in slots {
          dl_remove(s)
        }
      })
      let next_exp = match m.expanded_key {
        Some(k) => if find_item(keep, k) is Some(_) { Some(k) } else { None }
        None => None
      }
      (
        {
          ..m,
          tasks: keep,
          task_hists: prune_hists_for(m.task_hists, keep),
          expanded_key: next_exp,
          notice: "Cleared " + n.to_string() + " completed entries",
        },
        cmd,
      )
    }
    Msg::OpenFolder => {
      let dir = normalize_dir(m.dir)
      (
        m,
        @cmd.custom_cmd(fn(_sched) {
          let _ = @demos.mkdir_all(dir)
          dl_open_folder(dir)
        }),
      )
    }
    Msg::LoadSamples => {
      let samples = sample_tasks(1)
      let next_key = if m.next_key < 5 { 5 } else { m.next_key }
      let slots : Array[Int32] = []
      for t in m.tasks {
        if !t.simulated && t.slot >= 0 {
          slots.push(t.slot)
        }
      }
      // Replacing real rows with preview rows must tear down their engine
      // slots too so no download keeps running without a row managing it.
      let cmd = @cmd.custom_cmd(fn(_sched) {
        for s in slots {
          dl_remove(s)
        }
      })
      (
        {
          ..m,
          tasks: samples,
          next_key,
          filter: FilterTab::All,
          expanded_key: None,
          last_poll_s: -1.0,
          task_hists: sample_histories(samples),
          global_hist: synth_hist(26.0 * 1024.0 * 1024.0, 0.0),
          notice: "Sample preview rows loaded (no network traffic)",
        },
        cmd,
      )
    }
    Msg::SetFilter(f) => ({ ..m, filter: f, }, @cmd.none)
    Msg::ToggleDetail(key) => {
      let next = match m.expanded_key {
        Some(k) => if k == key { None } else { Some(key) }
        None => Some(key)
      }
      ({ ..m, expanded_key: next, }, @cmd.none)
    }
    Msg::TogglePauseAll => toggle_pause_all(m, emit)
    Msg::InputFocus(which) => ({ ..m, focused_input: which, }, @cmd.none)
    Msg::HotKey(key) =>
      if m.focused_input is None && (key == "p" || key == "P") {
        toggle_pause_all(m, emit)
      } else {
        (m, @cmd.none)
      }
    Msg::Poll => (m, poll_cmd(emit))
    Msg::ApplySnapshot(snap, now_s) =>
      (merge_snapshot(m, snap, now_s), @cmd.none)
  }
}

///|
fn subscriptions(m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  if has_active_work(m.tasks) {
    @sub.every(POLL_MS, emit(Msg::Poll))
  } else {
    @sub.none
  }
}
