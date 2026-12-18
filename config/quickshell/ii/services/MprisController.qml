pragma Singleton
pragma ComponentBehavior: Bound

// From https://git.outfoxxed.me/outfoxxed/nixnew
// It does not have a license, but the author is okay with redistribution.

import QtQml.Models
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import qs.modules.common

/**
 * A service that provides easy access to the active Mpris player.
 */
Singleton {
	id: root;
	property list<MprisPlayer> players: Mpris.players.values.filter(player => isRealPlayer(player));
	property MprisPlayer trackedPlayer: null;
	property MprisPlayer activePlayer: players.includes(trackedPlayer) ? trackedPlayer : (players.find(p => p.isPlaying) ?? players[0] ?? null);
	signal trackChanged(reverse: bool);

	property bool __reverse: false;

	property var activeTrack;

	readonly property bool hasActivePlasmaIntegration: Mpris.players.values.some(
		p => p.dbusName?.startsWith('org.mpris.MediaPlayer2.plasma-browser-integration')
	)
	// YouTube's silent autoplay previews on its home, search and channel pages
	function isPreview(player) {
		const url = `${player.metadata?.["xesam:url"] ?? ""}`;
		return /^https?:\/\/(www\.|m\.)?youtube\.com(\/|$)/.test(url) && !/youtube\.com\/(watch|shorts|live|embed|clip)/.test(url);
	}
	// Ads, and the short clips without an artist that web pages autoplay
	function isAd(player) {
		const title = player.trackTitle.trim();
		const source = `${player.metadata["mpris:trackid"] ?? ""} ${player.metadata["xesam:url"] ?? ""}`;
		if (/spotify[:\/]ad[:\/]|spotify\.com\/ad\//.test(source)) return true;
		if (/^(advertisement|sponsored|ad|ads|spotify)$/i.test(title)) return true;
		const isBrowser = /\.(chromium|chrome|firefox|brave|edge|zen|plasma-browser-integration)/i.test(player.dbusName);
		return isBrowser && !player.trackArtist && player.lengthSupported && player.length > 0 && player.length <= 31;
	}
	function isRealPlayer(player) {
        // Apps that are open but have nothing loaded, like Stremio sitting in the background
        if (!player.trackTitle || player.playbackState === MprisPlaybackState.Stopped || isAd(player) || isPreview(player)) return false;
        if (!Config.options.media.filterDuplicatePlayers) {
            return true;
        }
        return (
            // Remove native browser buses only if plasma-browser-integration is actually active on D-Bus
            !(hasActivePlasmaIntegration && player.dbusName.startsWith('org.mpris.MediaPlayer2.firefox')) && !(hasActivePlasmaIntegration && player.dbusName.startsWith('org.mpris.MediaPlayer2.chromium')) &&
            // playerctld just copies other buses and we don't need duplicates
            !player.dbusName?.startsWith('org.mpris.MediaPlayer2.playerctld') &&
            // Non-instance mpd bus
            !(player.dbusName?.endsWith('.mpd') && !player.dbusName.endsWith('MediaPlayer2.mpd')));
    }

	// What is playing comes before what is paused
	function followPlaying() {
		if (!activePlayer?.isPlaying) trackedPlayer = players.find(p => p.isPlaying) ?? trackedPlayer;
	}
	onPlayersChanged: followPlaying();

	// Original stuff from fox below
	Instantiator {
		model: Mpris.players;

		Connections {
			required property MprisPlayer modelData;
			target: modelData;

			Component.onCompleted: {
				if (root.trackedPlayer == null || modelData.isPlaying && root.isRealPlayer(modelData)) {
					root.trackedPlayer = modelData;
				}
			}

			function onPlaybackStateChanged() {
				if (modelData.isPlaying && root.isRealPlayer(modelData)) root.trackedPlayer = modelData;
				else root.followPlaying();
			}
		}
	}

	Connections {
		target: activePlayer

		function onPostTrackChanged() {
			root.updateTrack();
		}

		function onTrackArtUrlChanged() {
			// console.log("arturl:", activePlayer.trackArtUrl)
			// root.updateTrack();
			if (root.activePlayer.uniqueId == root.activeTrack.uniqueId && root.activePlayer.trackArtUrl != root.activeTrack.artUrl) {
				// cantata likes to send cover updates *BEFORE* updating the track info.
				// as such, art url changes shouldn't be able to break the reverse animation
				const r = root.__reverse;
				root.updateTrack();
				root.__reverse = r;

			}
		}
	}

	onActivePlayerChanged: this.updateTrack();

	function updateTrack() {
		//console.log(`update: ${this.activePlayer?.trackTitle ?? ""} : ${this.activePlayer?.trackArtists}`)
		this.activeTrack = {
			uniqueId: this.activePlayer?.uniqueId ?? 0,
			artUrl: this.activePlayer?.trackArtUrl ?? "",
			title: this.activePlayer?.trackTitle || Translation.tr("Unknown Title"),
			artist: this.activePlayer?.trackArtist || Translation.tr("Unknown Artist"),
			album: this.activePlayer?.trackAlbum || Translation.tr("Unknown Album"),
		};

		this.trackChanged(__reverse);
		this.__reverse = false;
	}

	property bool isPlaying: this.activePlayer && this.activePlayer.isPlaying;
	property bool canTogglePlaying: this.activePlayer?.canTogglePlaying ?? false;
	function togglePlaying() {
		if (this.canTogglePlaying) this.toggle(this.activePlayer);
	}
	// Some apps (Stremio) ignore the separate Play and Pause commands togglePlaying() sends
	function toggle(player: MprisPlayer) {
		if (player?.canTogglePlaying)
			Quickshell.execDetached(["busctl", "--user", "call", player.dbusName, "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player", "PlayPause"]);
	}
	// Stremio also accepts volume changes without applying them
	function hasOwnVolume(player: MprisPlayer): bool {
		return (player?.volumeSupported ?? false) && player.canControl && !/\.stremio/i.test(player.dbusName);
	}

	// One entry for each thing playing: browsers report theirs twice
	function distinct(players) {
		let filtered = [];
		let used = new Set();

		for (let i = 0; i < players.length; ++i) {
			if (used.has(i))
				continue;
			let p1 = players[i];
			let group = [i];

			// Find duplicates by trackTitle prefix
			for (let j = i + 1; j < players.length; ++j) {
				let p2 = players[j];
				if (p1.trackTitle && p2.trackTitle && (p1.trackTitle.includes(p2.trackTitle) || p2.trackTitle.includes(p1.trackTitle)) || (Math.abs(p1.position - p2.position) <= 2 && Math.abs(p1.length - p2.length) <= 2)) {
					group.push(j);
				}
			}

			// Pick the one with non-empty trackArtUrl, or fallback to the first
			let chosenIdx = group.find(idx => players[idx].trackArtUrl && players[idx].trackArtUrl.length > 0);
			if (chosenIdx === undefined)
				chosenIdx = group[0];

			filtered.push(players[chosenIdx]);
			group.forEach(idx => used.add(idx));
		}
		return filtered;
	}

	// The website for a browser, otherwise the app
	function sourceName(player: MprisPlayer): string {
		const host = `${player?.metadata?.["xesam:url"] ?? ""}`.match(/^https?:\/\/(?:www\.|m\.|open\.)?([^\/:]+)/)?.[1];
		const known = { "youtube.com": "YouTube", "music.youtube.com": "YouTube Music", "spotify.com": "Spotify", "soundcloud.com": "SoundCloud", "instagram.com": "Instagram", "tiktok.com": "TikTok", "netflix.com": "Netflix", "twitch.tv": "Twitch", "x.com": "X", "facebook.com": "Facebook" };
		return known[host] ?? host ?? player?.identity ?? "";
	}
	function sourceIcon(player: MprisPlayer): string {
		return player ? Quickshell.iconPath(AppSearch.guessIcon(player.desktopEntry || player.identity), "image-missing") : "";
	}

	property bool canGoPrevious: this.activePlayer?.canGoPrevious ?? false;
	function previous() {
		if (this.canGoPrevious) {
			this.__reverse = true;
			this.activePlayer.previous();
		}
	}

	property bool canGoNext: this.activePlayer?.canGoNext ?? false;
	function next() {
		if (this.canGoNext) {
			this.__reverse = false;
			this.activePlayer.next();
		}
	}

	property bool canChangeVolume: this.activePlayer && this.activePlayer.volumeSupported && this.activePlayer.canControl;

	property bool loopSupported: this.activePlayer && this.activePlayer.loopSupported && this.activePlayer.canControl;
	property var loopState: this.activePlayer?.loopState ?? MprisLoopState.None;
	function setLoopState(loopState: var) {
		if (this.loopSupported) {
			this.activePlayer.loopState = loopState;
		}
	}

	property bool shuffleSupported: this.activePlayer && this.activePlayer.shuffleSupported && this.activePlayer.canControl;
	property bool hasShuffle: this.activePlayer?.shuffle ?? false;
	function setShuffle(shuffle: bool) {
		if (this.shuffleSupported) {
			this.activePlayer.shuffle = shuffle;
		}
	}

	function setActivePlayer(player: MprisPlayer) {
		const targetPlayer = player ?? Mpris.players[0];
		console.log(`[Mpris] Active player ${targetPlayer} << ${activePlayer}`)

		if (targetPlayer && this.activePlayer) {
			this.__reverse = Mpris.players.indexOf(targetPlayer) < Mpris.players.indexOf(this.activePlayer);
		} else {
			// always animate forward if going to null
			this.__reverse = false;
		}

		this.trackedPlayer = targetPlayer;
	}

	IpcHandler {
		target: "mpris"

		function pauseAll(): void {
			for (const player of Mpris.players.values) {
				if (player.canPause && player.isPlaying) root.toggle(player);
			}
		}

		// Headset buttons and media keys
		function playPause(): void { root.followPlaying(); root.togglePlaying(); }
		function previous(): void { root.followPlaying(); root.previous(); }
		function next(): void {
			root.followPlaying();
			if (root.canGoNext) root.next();
			else if (root.activePlayer?.canSeek && root.activePlayer.lengthSupported) root.activePlayer.position = root.activePlayer.length; // Nothing queued: skip to the end
		}
		function current(): string { return `${root.activePlayer?.identity ?? "none"}: ${root.activePlayer?.trackTitle ?? ""} (${root.isPlaying ? "playing" : "paused"})`; }
	}
}
