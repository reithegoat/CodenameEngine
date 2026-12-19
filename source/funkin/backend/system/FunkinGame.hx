package funkin.backend.system;

import funkin.options.PlayerSettings;
import flixel.input.keyboard.FlxKey;
import flixel.FlxGame;
import flixel.FlxG;
import funkin.backend.system.modules.CrashHandler;
import openfl.events.KeyboardEvent;
import openfl.events.Event;

class FunkinGame extends FlxGame {
	var skipNextTickUpdate:Bool = false;
	var manualPause:Bool = false; //fake autopause
	var fullscreenTogglePending:Bool = false;
	var fullscreenRequestInProgress:Bool = false;
	var fullscreenTarget:Bool = false;
	var fullscreenRetryCount:Int = 0;
	var fullscreenStableFrames:Int = 0;
	var windowGeometryRestorePending:Bool = false;
	var windowGeometryRestoreDelay:Int = 0;
	var windowGeometryRestoreStage:Int = 0;
	var savedWindowX:Int = 0;
	var savedWindowY:Int = 0;
	var savedWindowWidth:Int = 0;
	var savedWindowHeight:Int = 0;
	var hasSavedWindowGeometry:Bool = false;

	public override function switchState() {
		super.switchState();
		// draw once to put all images in gpu then put the last update time to now to prevent lag spikes or whatever
		draw();
		ticks = getTicks();
		skipNextTickUpdate = true;
	}

	override function __enterFrame(deltaTime:Float) {
		// The state that threw must not update again, or it throws on every frame.
		if (CrashHandler.blocking) {
			ticks = getTicks();
			try {
				draw();
			} catch (_:Dynamic) {}
			return;
		}
		if (skipNextTickUpdate != (skipNextTickUpdate = false)) ticks = getTicks();
		if (manualPause) {
			var prevAutoPause = FlxG.autoPause;
			FlxG.autoPause = true;
			super.__enterFrame(deltaTime);
			FlxG.autoPause = prevAutoPause;
			draw();
			return;
		}
		super.__enterFrame(deltaTime);
	}

	override function step(deltaTime:Float) {
		super.step(deltaTime);
		#if desktop
		#if FLX_RECORD
		if (replaying) return;
		#end

		if (fullscreenRequestInProgress) return;

		if (windowGeometryRestorePending) {
			if (windowGeometryRestoreDelay > 0) {
				windowGeometryRestoreDelay--;
			} else if (windowGeometryRestoreStage == 0) {
				var window = FlxG.stage.window;
				window.maximized = false;
				windowGeometryRestoreStage = 1;
				windowGeometryRestoreDelay = 2;
			} else {
				restoreWindowSizeAndPosition();
			}
			return;
		}

		if (fullscreenTogglePending) {
			if (FlxG.stage.window.fullscreen == fullscreenTarget) {
				if (FlxG.fullscreen != fullscreenTarget) {
					requestFullscreen(fullscreenTarget);
				}
				if (FlxG.fullscreen == fullscreenTarget) {
					fullscreenStableFrames++;
					if (fullscreenStableFrames >= 2) {
						fullscreenRequestInProgress = true;
						fullscreenTogglePending = false;
						if (!fullscreenTarget) restoreWindowGeometry();
						fullscreenRequestInProgress = false;
					}
				} else {
					fullscreenStableFrames = 0;
				}
			} else {
				fullscreenStableFrames = 0;
				if (fullscreenRetryCount < 5) {
					fullscreenRetryCount++;
					requestFullscreen(fullscreenTarget);
				} else {
					fullscreenTogglePending = false;
				}
			}
			return;
		}

		if (funkin.options.PlayerSettings.solo.controls.FULLSCREEN) {
			fullscreenTarget = !FlxG.fullscreen;
			if (fullscreenTarget) saveWindowGeometry();
			fullscreenTogglePending = true;
			fullscreenRetryCount = 0;
			fullscreenStableFrames = 0;
			requestFullscreen(fullscreenTarget);
		}
		#end
	}

	function requestFullscreen(target:Bool):Void {
		fullscreenRequestInProgress = true;
		FlxG.fullscreen = target;
		fullscreenRequestInProgress = false;
	}

	function saveWindowGeometry():Void {
		var window = FlxG.stage.window;
		savedWindowX = window.x;
		savedWindowY = window.y;
		savedWindowWidth = window.width;
		savedWindowHeight = window.height;
		hasSavedWindowGeometry = true;
	}

	function restoreWindowGeometry():Void {
		if (!hasSavedWindowGeometry) return;
		windowGeometryRestorePending = true;
		windowGeometryRestoreDelay = 2;
		windowGeometryRestoreStage = 0;
	}

	function restoreWindowSizeAndPosition():Void {
		var window = FlxG.stage.window;
		window.resize(savedWindowWidth, savedWindowHeight);
		window.move(savedWindowX, savedWindowY);
		windowGeometryRestorePending = false;
		hasSavedWindowGeometry = false;
	}

	override public function onFocus(_):Void {
		if (manualPause) return;
		super.onFocus(_);
	}

	override public function onFocusLost(event:Event):Void {
		if (manualPause) return;
		super.onFocusLost(event);
	}

	public function toggleManualPause() {
		var prevAutoPause = FlxG.autoPause;
		FlxG.autoPause = true;

		if (!manualPause) {
			onFocusLost(null);
			manualPause = true;
		} else {
			manualPause = false;
			onFocus(null);
		}
		FlxG.autoPause = prevAutoPause;
	}
}
