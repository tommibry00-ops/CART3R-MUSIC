(() => {
  const DB_NAME = 'carter-music-library';
  const DB_VERSION = 1;
  const STORE = 'tracks';
  const $ = (id) => document.getElementById(id);
  const audio = $('audio');
  let db;
  let tracks = [];
  let playlists = loadPlaylists();
  let queue = [];
  let queueIndex = -1;
  let shuffleOn = false;
  let repeatOn = false;
  let deferredInstall;
  let objectUrl;
  let activePlaylist = 'all';
  let toastTimer;

  function openDB() {
    return new Promise((resolve, reject) => {
      const request = indexedDB.open(DB_NAME, DB_VERSION);
      request.onupgradeneeded = () => {
        const store = request.result.createObjectStore(STORE, { keyPath: 'id' });
        store.createIndex('addedAt', 'addedAt');
      };
      request.onsuccess = () => resolve(request.result);
      request.onerror = () => reject(request.error);
    });
  }
  function transaction(mode = 'readonly') { return db.transaction(STORE, mode).objectStore(STORE); }
  function allRecords() {
    return new Promise((resolve, reject) => {
      const request = transaction().getAll();
      request.onsuccess = () => resolve(request.result.sort((a, b) => a.addedAt - b.addedAt));
      request.onerror = () => reject(request.error);
    });
  }
  function saveRecord(record) {
    return new Promise((resolve, reject) => {
      const request = transaction('readwrite').put(record);
      request.onsuccess = resolve;
      request.onerror = () => reject(request.error);
    });
  }
  function deleteRecord(id) {
    return new Promise((resolve, reject) => {
      const request = transaction('readwrite').delete(id);
      request.onsuccess = resolve;
      request.onerror = () => reject(request.error);
    });
  }
  function loadPlaylists() {
    try { return JSON.parse(localStorage.getItem('carter-playlists') || '{}'); }
    catch { return {}; }
  }
  function savePlaylists() { localStorage.setItem('carter-playlists', JSON.stringify(playlists)); }
  function safeText(value) { return String(value).replace(/[&<>"']/g, (c) => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c])); }
  function formatTime(seconds) {
    if (!Number.isFinite(seconds)) return '0:00';
    return `${Math.floor(seconds / 60)}:${String(Math.floor(seconds % 60)).padStart(2, '0')}`;
  }
  function showToast(message) {
    $('toast').textContent = message;
    $('toast').classList.add('show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => $('toast').classList.remove('show'), 2600);
  }
  function visibleTracks() {
    const query = $('search').value.trim().toLowerCase();
    return tracks.filter((track) => {
      const inList = activePlaylist === 'all' || (playlists[activePlaylist] || []).includes(track.id);
      return inList && (!query || `${track.title} ${track.artist}`.toLowerCase().includes(query));
    });
  }
  function renderPlaylists() {
    const select = $('playlist-filter');
    select.innerHTML = '<option value="all">All songs</option>';
    for (const name of Object.keys(playlists).sort()) {
      const option = document.createElement('option');
      option.value = name;
      option.textContent = name;
      select.append(option);
    }
    select.value = activePlaylist in playlists || activePlaylist === 'all' ? activePlaylist : 'all';
    const chips = $('playlist-chips');
    chips.innerHTML = '';
    for (const name of Object.keys(playlists).sort()) {
      const chip = document.createElement('button');
      chip.className = `chip${name === activePlaylist ? ' selected' : ''}`;
      chip.textContent = name;
      chip.onclick = () => { activePlaylist = name; render(); };
      chips.append(chip);
    }
  }
  function render() {
    renderPlaylists();
    const visible = visibleTracks();
    $('track-list').innerHTML = '';
    $('empty-state').classList.toggle('hidden', visible.length > 0);
    $('track-list').classList.toggle('hidden', visible.length === 0);
    visible.forEach((track, i) => {
      const row = document.createElement('li');
      row.className = 'track-row';
      const isCurrent = currentTrack()?.id === track.id;
      row.innerHTML = `<span class="track-index">${isCurrent && !audio.paused ? '♫' : String(i + 1).padStart(2, '0')}</span><span class="song-mark">♫</span><button class="song-copy" type="button" aria-label="Play ${safeText(track.title)}"><div class="song-title">${safeText(track.title)}</div><div class="song-subtitle">${safeText(track.artist || 'Unknown artist')}</div></button><span class="row-duration">${formatTime(track.duration)}</span><span class="row-actions"></span>`;
      row.querySelector('.song-copy').onclick = () => playTrack(track, visible);
      const actions = row.querySelector('.row-actions');
      if (Object.keys(playlists).length) {
        const add = document.createElement('button');
        add.className = 'small-action'; add.title = 'Add to playlist'; add.setAttribute('aria-label', 'Add to playlist'); add.textContent = '+';
        add.onclick = () => addToPlaylist(track);
        actions.append(add);
      }
      const remove = document.createElement('button');
      remove.className = 'small-action'; remove.title = 'Remove song'; remove.setAttribute('aria-label', `Remove ${track.title}`); remove.textContent = '×';
      remove.onclick = () => removeTrack(track);
      actions.append(remove);
      $('track-list').append(row);
    });
    updateCurrentUI();
  }
  function currentTrack() { return queue[queueIndex] || null; }
  function updateCurrentUI() {
    const track = currentTrack();
    $('current-title').textContent = track?.title || 'Nothing playing';
    $('current-artist').textContent = track?.artist || (tracks.length ? 'Choose a song from your library' : 'Import audio you own to get started');
    $('play').textContent = audio.paused ? '▶' : 'Ⅱ';
    $('play').setAttribute('aria-label', audio.paused ? 'Play' : 'Pause');
    $('shuffle').classList.toggle('active', shuffleOn);
    $('repeat').classList.toggle('active', repeatOn);
    $('repeat').setAttribute('aria-label', repeatOn ? 'Repeat on' : 'Repeat off');
    if ('mediaSession' in navigator) {
      navigator.mediaSession.playbackState = audio.paused ? 'paused' : 'playing';
      if (track) navigator.mediaSession.metadata = new MediaMetadata({ title: track.title, artist: track.artist || 'Unknown artist', album: 'CART3R MUSIC' });
    }
  }
  function playTrack(track, list = tracks) {
    queue = [...list];
    queueIndex = queue.findIndex((item) => item.id === track.id);
    startCurrent();
  }
  function startCurrent() {
    const track = currentTrack();
    if (!track) return;
    if (objectUrl) URL.revokeObjectURL(objectUrl);
    objectUrl = URL.createObjectURL(track.blob);
    audio.src = objectUrl;
    audio.play().then(updateCurrentUI).catch(() => showToast('Tap play to start this song.'));
    updateCurrentUI();
    render();
  }
  function move(direction) {
    if (!queue.length) return;
    if (shuffleOn && direction > 0) queueIndex = Math.floor(Math.random() * queue.length);
    else queueIndex = (queueIndex + direction + queue.length) % queue.length;
    startCurrent();
  }
  async function importFiles(files) {
    const audioFiles = [...files].filter((file) => file.type.startsWith('audio/') || /\.(mp3|m4a|aac|wav|flac|ogg|opus|aiff?)$/i.test(file.name));
    if (!audioFiles.length) { showToast('Choose an audio file to import.'); return; }
    let imported = 0;
    for (const file of audioFiles) {
      const id = crypto.randomUUID ? crypto.randomUUID() : `${Date.now()}-${Math.random()}`;
      const temp = new Audio();
      const tempUrl = URL.createObjectURL(file);
      const duration = await new Promise((resolve) => {
        temp.preload = 'metadata'; temp.src = tempUrl;
        temp.onloadedmetadata = () => { resolve(Number.isFinite(temp.duration) ? temp.duration : 0); URL.revokeObjectURL(tempUrl); };
        temp.onerror = () => { resolve(0); URL.revokeObjectURL(tempUrl); };
        setTimeout(() => { URL.revokeObjectURL(tempUrl); resolve(0); }, 8000);
      });
      const title = file.name.replace(/\.[^.]+$/, '').replace(/[_-]+/g, ' ').trim() || file.name;
      try { await saveRecord({ id, title, artist: 'Unknown artist', duration, blob: file, addedAt: Date.now() + imported }); imported++; }
      catch { showToast('Device storage is full. Some songs could not be saved.'); break; }
    }
    tracks = await allRecords();
    render();
    $('file-picker').value = '';
    showToast(`${imported} song${imported === 1 ? '' : 's'} imported for offline listening.`);
  }
  async function removeTrack(track) {
    if (!confirm(`Remove “${track.title}” from this device?`)) return;
    await deleteRecord(track.id);
    for (const name of Object.keys(playlists)) playlists[name] = playlists[name].filter((id) => id !== track.id);
    savePlaylists();
    if (currentTrack()?.id === track.id) { audio.pause(); audio.removeAttribute('src'); queue = []; queueIndex = -1; }
    tracks = await allRecords(); render(); showToast('Song removed from this device.');
  }
  function createPlaylist() {
    const name = prompt('Name your playlist:');
    if (!name) return;
    const trimmed = name.trim();
    if (!trimmed) return;
    if (playlists[trimmed]) { showToast('That playlist already exists.'); return; }
    playlists[trimmed] = [];
    activePlaylist = trimmed;
    savePlaylists(); render(); showToast(`Playlist “${trimmed}” created.`);
  }
  function addToPlaylist(track) {
    const names = Object.keys(playlists).sort();
    const name = prompt(`Add “${track.title}” to which playlist?\n\n${names.join(', ')}`);
    if (!name || !playlists[name]) { if (name) showToast('Choose a playlist name from the list.'); return; }
    if (!playlists[name].includes(track.id)) playlists[name].push(track.id);
    savePlaylists(); render(); showToast(`Added to ${name}.`);
  }

  $('file-picker').addEventListener('change', (event) => importFiles(event.target.files));
  $('new-playlist').addEventListener('click', createPlaylist);
  $('playlist-filter').addEventListener('change', (event) => { activePlaylist = event.target.value; render(); });
  $('search').addEventListener('input', render);
  $('play').addEventListener('click', () => {
    if (!currentTrack()) { const first = visibleTracks()[0]; if (first) playTrack(first); return; }
    if (audio.paused) audio.play().catch(() => {}); else audio.pause();
    updateCurrentUI();
  });
  $('previous').addEventListener('click', () => { if (audio.currentTime > 3) audio.currentTime = 0; else move(-1); });
  $('next').addEventListener('click', () => move(1));
  $('shuffle').addEventListener('click', () => { shuffleOn = !shuffleOn; updateCurrentUI(); });
  $('repeat').addEventListener('click', () => { repeatOn = !repeatOn; audio.loop = repeatOn; updateCurrentUI(); });
  $('seek').addEventListener('input', (event) => { if (Number.isFinite(audio.duration)) audio.currentTime = (Number(event.target.value) / 1000) * audio.duration; });
  audio.addEventListener('timeupdate', () => {
    const duration = Number.isFinite(audio.duration) ? audio.duration : 0;
    $('seek').value = duration ? String(Math.round(audio.currentTime / duration * 1000)) : '0';
    $('elapsed').textContent = formatTime(audio.currentTime);
    $('remaining').textContent = `-${formatTime(Math.max(0, duration - audio.currentTime))}`;
  });
  audio.addEventListener('play', () => { updateCurrentUI(); render(); });
  audio.addEventListener('pause', () => { updateCurrentUI(); render(); });
  audio.addEventListener('ended', () => { if (!repeatOn) move(1); });
  audio.addEventListener('error', () => { if (currentTrack()) showToast('This audio format may not be supported by this browser.'); });
  if ('mediaSession' in navigator) {
    const setMediaAction = (action, handler) => { try { navigator.mediaSession.setActionHandler(action, handler); } catch { /* Optional browser control. */ } };
    setMediaAction('play', () => audio.play());
    setMediaAction('pause', () => audio.pause());
    setMediaAction('previoustrack', () => move(-1));
    setMediaAction('nexttrack', () => move(1));
    setMediaAction('seekto', (details) => { if (details.seekTime != null) audio.currentTime = details.seekTime; });
  }
  window.addEventListener('beforeinstallprompt', (event) => { event.preventDefault(); deferredInstall = event; $('install-button').classList.remove('hidden'); });
  $('install-button').addEventListener('click', async () => { if (!deferredInstall) return; deferredInstall.prompt(); await deferredInstall.userChoice; deferredInstall = null; $('install-button').classList.add('hidden'); });
  if ('serviceWorker' in navigator && location.protocol.startsWith('http')) navigator.serviceWorker.register('./service-worker.js').catch(() => {});

  openDB().then(async (opened) => { db = opened; tracks = await allRecords(); render(); })
    .catch(() => showToast('This browser could not open music storage. Try a current version of Safari or Chrome.'));
})();
