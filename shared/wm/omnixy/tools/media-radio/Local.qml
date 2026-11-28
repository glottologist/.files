import QtQuick
import Quickshell
import Quickshell.Io
import "Model.js" as Model

// The local half of the media-radio panel: the music files under ~/Music,
// played by an mpv daemon of their own under omnixy-local.service (record:
// agents/2026-11-27-002). The library holds about a hundred thousand files, so
// it is read with find one folder at a time and searched by name only when
// asked; opening the panel never walks the whole tree.
//
// mpv reads each file's tags as it plays, so the shell's MPRIS service reports
// a real title, artist and album here as it does for Plex, with nothing
// injected from the panel.
Item {
  id: root

  readonly property string musicRoot: Model.localRoot(Quickshell.env("HOME"))
  readonly property string socketPath: Model.localSocketPath(Quickshell.env("XDG_RUNTIME_DIR"))
  readonly property string playlistPath: Model.localPlaylistPath(Quickshell.env("XDG_RUNTIME_DIR"))

  // The folder on show, relative to musicRoot, with "" for the root. It lives
  // here rather than in the panel, so a reopened panel returns to it.
  property string path: ""
  property var listing: ({ folders: [], tracks: [] })
  property var results: ({ folders: [], tracks: [] })
  property bool running: false
  property bool loading: false
  property bool searching: false
  property string error: ""

  readonly property bool busy: unitProc.running || playlistProc.running || mpvProc.running || settle.running

  property var _afterStart: null
  property bool _stopping: false
  property bool _appendNext: false

  function probe() {
    if (probeProc.running) return
    probeProc.command = Model.mpvReadyCommand(socketPath)
    probeProc.running = true
  }

  function refresh() {
    error = ""
    probe()
    list()
  }

  // A listing still running for a folder the user has since left is not
  // restarted here; its exit handler sees the change and reads the new one.
  function list() {
    loading = true
    if (listProc.running) return
    listProc.folder = path
    listProc.command = Model.localListCommand(Model.localJoin(musicRoot, path))
    listProc.running = true
  }

  function open(folder) {
    path = String(folder || "")
    listing = { folders: [], tracks: [] }
    error = ""
    list()
  }

  function up() {
    open(Model.localParent(path))
  }

  function search(query) {
    var wanted = String(query || "").trim()
    if (!wanted || searchProc.running) return
    searching = true
    error = ""
    results = { folders: [], tracks: [] }
    searchProc.command = Model.localSearchCommand(musicRoot, wanted, Model.LOCAL_SEARCH_LIMIT)
    searchProc.running = true
  }

  function clearResults() {
    results = { folders: [], tracks: [] }
  }

  // A track is loaded on its own; a folder becomes a playlist of every track
  // beneath it, which replaces the queue or joins it.
  function play(item, append) {
    if (!item) return
    if (String(item.kind || "") === "localFolder") playFolder(item.path, append)
    else playTrack(item, append)
  }

  function queue(item) {
    play(item, true)
  }

  function playTrack(item, append) {
    error = ""
    sendToMpv(Model.mpvLoadPayload([Model.localJoin(musicRoot, item.path)], append === true))
  }

  function playFolder(folder, append) {
    if (playlistProc.running) return
    error = ""
    _appendNext = append === true
    playlistProc.command = Model.localPlaylistCommand(Model.localJoin(musicRoot, folder), playlistPath)
    playlistProc.running = true
  }

  function stop() {
    if (!running) return
    sendToMpv(Model.mpvStopPayload())
  }

  function sendToMpv(payload) {
    if (!payload || mpvProc.running) return
    withDaemon(function() {
      mpvProc.payload = payload
      mpvProc.command = Model.mpvCommand(root.socketPath)
      mpvProc.running = true
    })
  }

  function withDaemon(action) {
    if (running) {
      action()
      return
    }
    if (unitProc.running) return
    _afterStart = action
    _stopping = false
    unitProc.command = Model.startUnitCommand(Model.LOCAL_UNIT)
    unitProc.running = true
  }

  function startDaemon() {
    withDaemon(function() { root.probe() })
  }

  function stopDaemon() {
    if (unitProc.running) return
    _afterStart = null
    _stopping = true
    settle.stop()
    settle.pendingAction = null
    unitProc.command = Model.stopUnitCommand(Model.LOCAL_UNIT)
    unitProc.running = true
  }

  Process {
    id: probeProc
    running: false
    command: []
    onExited: function(exitCode) {
      root.running = exitCode === 0
    }
  }

  // find reports an unreadable entry on stderr and exits non-zero while still
  // printing everything it could read, so only a listing with nothing in it
  // counts as a failure.
  Process {
    id: listProc
    property string folder: ""
    running: false
    command: []
    stdout: StdioCollector { id: listOut; waitForEnd: true }
    stderr: StdioCollector { id: listErr; waitForEnd: true }
    onExited: function(exitCode) {
      if (listProc.folder !== root.path) {
        Qt.callLater(root.list)
        return
      }
      root.loading = false
      if (exitCode !== 0 && listOut.text.trim() === "") {
        root.listing = { folders: [], tracks: [] }
        root.error = Model.errorText(listErr.text, "Could not read that folder")
        return
      }
      root.listing = Model.parseLocalListing(listOut.text, listProc.folder)
    }
  }

  Process {
    id: searchProc
    running: false
    command: []
    stdout: StdioCollector { id: searchOut; waitForEnd: true }
    stderr: StdioCollector { id: searchErr; waitForEnd: true }
    onExited: function(exitCode) {
      root.searching = false
      var found = Model.parseLocalSearch(searchOut.text)
      if (exitCode !== 0 && Model.localResultCount(found) === 0) {
        root.error = Model.errorText(searchErr.text, "Could not search your music")
        return
      }
      root.results = found
    }
  }

  Process {
    id: playlistProc
    running: false
    command: []
    stderr: StdioCollector { id: playlistErr; waitForEnd: true }
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        root.error = Model.errorText(playlistErr.text, "That folder holds no music.")
        return
      }
      root.sendToMpv(Model.mpvLoadListPayload(root.playlistPath, root._appendNext))
    }
  }

  // socat carries one batch of IPC commands and then leaves; closing stdin is
  // what ends it, so the write channel is shut as soon as the payload is in.
  Process {
    id: mpvProc
    property string payload: ""
    running: false
    command: []
    stdinEnabled: true
    stderr: StdioCollector { id: mpvErr; waitForEnd: true }
    onStarted: {
      write(payload)
      payload = ""
      stdinEnabled = false
    }
    onExited: function(exitCode) {
      stdinEnabled = true
      if (exitCode !== 0) root.error = Model.errorText(mpvErr.text, "The local player did not accept that")
    }
  }

  Process {
    id: unitProc
    running: false
    command: []
    stderr: StdioCollector { id: unitErr; waitForEnd: true }
    onExited: function(exitCode) {
      var next = root._afterStart
      var stopping = root._stopping
      root._afterStart = null
      root._stopping = false

      if (exitCode !== 0) {
        root.error = Model.errorText(unitErr.text,
          stopping ? "Could not stop the local player" : "Could not start the local player")
        if (!stopping) root.running = false
        return
      }

      if (stopping) {
        root.running = false
        return
      }

      settle.pendingAction = next
      settle.attempts = 0
      settle.restart()
    }
  }

  // mpv creates its IPC socket a moment after the unit reports active, and a
  // command written before then would find nothing listening, so the wait is
  // on a connection that succeeds rather than on systemd's word.
  Timer {
    id: settle
    property var pendingAction: null
    property int attempts: 0
    interval: 150
    repeat: false
    onTriggered: {
      settleProbe.command = Model.mpvReadyCommand(root.socketPath)
      settleProbe.running = true
    }
  }

  Process {
    id: settleProbe
    running: false
    command: []
    onExited: function(exitCode) {
      root.running = exitCode === 0
      if (!root.running) {
        settle.attempts = settle.attempts + 1
        if (settle.attempts < 20) {
          settle.restart()
          return
        }
        settle.pendingAction = null
        root.error = "The local player did not come up"
        return
      }
      var action = settle.pendingAction
      settle.pendingAction = null
      if (action) action()
    }
  }
}
