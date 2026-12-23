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
  let fname = filename_from_url(url, "download_" + key.to_string() + ".bin")
  let task = make_queued_task(key, -1, url, fname)
  let tasks = m.tasks.copy()
  tasks.push(task)
  let next = {
    ..m,
    url_input: "",
    dir,
    tasks,
    next_key: key + 1,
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
/// Command that tries `dl_resume` once, re-emitting `ResumeAttempt` on retryable
/// failure. `ResumeAttempt` re-checks model state before acting, so a user
/// Pause/Cancel/Remove issued in between is never overwritten by a stale retry.
fn resume_cmd(
  slot : Int32,
  restart : Bool,
  key : Int32,
  attempt : Int32,
  emit : @cmd.Emit[Msg],
) -> @cmd.Cmd {
  @cmd.custom_cmd(fn(sched) {
    let r = dl_resume(slot, restart)
    if r < 0 && attempt < MAX_RESUME_ATTEMPTS {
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
        return (m, @cmd.none)
      }
      let slot = t.slot
      let restart = for_retry && t.status == RowStatus::Canceled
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
      let m1 = {
        ..m,
        tasks,
        notice: "Removed " + t.filename + " from list (downloaded file kept)",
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
fn poll_cmd(emit : @cmd.Emit[Msg]) -> @cmd.Cmd {
  @cmd.custom_cmd(fn(sched) {
    let snap = dl_snapshot()
    let now_s = @demos.now()
    sched.add(emit(Msg::ApplySnapshot(snap, now_s)))
  })
}

///|
fn has_active_work(m : Model) -> Bool {
  for t in m.tasks {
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
    Msg::AddUrl => start_new_url(m, m.url_input, m.dir, emit)
    Msg::DirInput(s) => ({ ..m, dir: s, }, @cmd.none)
    Msg::LimitInput(s) =>
      match parse_limit_kbps(s) {
        Some(kbps) =>
          (
            { ..m, limit_text: s, limit_kbps: kbps, },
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
      if find_item(m.tasks, key) is None {
        // Row was removed before the engine finished starting it: clean up
        // the orphaned engine slot so it does not download unattended.
        if slot >= 0 {
          return (m, @cmd.custom_cmd(fn(_sched) { dl_remove(slot) }))
        }
        (m, @cmd.none)
      } else {
        let tasks = map_item(m.tasks, key, fn(r) {
          if slot < 0 {
            {
              ..r,
              slot: -1,
              status: RowStatus::Failed,
              err_code: 2,
              err_detail: 0,
            }
          } else {
            { ..r, slot, }
          }
        })
        let notice = if slot < 0 {
          "Could not start download (task pool full, max " +
          MAX_ENGINE_SLOTS.to_string() +
          ")"
        } else {
          m.notice
        }
        ({ ..m, tasks, notice, }, @cmd.none)
      }
    Msg::Pause(key) => pause_task(m, key)
    Msg::Resume(key) => start_resume(m, key, false, emit)
    Msg::Retry(key) => start_resume(m, key, true, emit)
    Msg::ResumeAttempt(key, restart, attempt) =>
      // Only continue a retry if the row is still in the resume-pending state.
      match find_item(m.tasks, key) {
        Some(t) =>
          if !t.simulated &&
            t.slot >= 0 &&
            t.status == RowStatus::Queued &&
            attempt < MAX_RESUME_ATTEMPTS {
            (m, resume_cmd(t.slot, restart, key, attempt, emit))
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
      (
        {
          ..m,
          tasks: keep,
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
    Msg::LoadSamples =>
      (
        {
          ..m,
          tasks: sample_tasks(m.next_key),
          next_key: m.next_key + 4,
          notice: "Sample preview rows loaded (no network traffic)",
        },
        @cmd.none,
      )
    Msg::Poll => (m, poll_cmd(emit))
    Msg::ApplySnapshot(snap, now_s) =>
      (merge_snapshot(m, snap, now_s), @cmd.none)
  }
}

///|
fn subscriptions(m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  if has_active_work(m) {
    @sub.every(POLL_MS, emit(Msg::Poll))
  } else {
    @sub.none
  }
}
