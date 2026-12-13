#!/usr/bin/env python3
"""Test SpriteFrames loading on Windows headless using GDScript directly"""

import subprocess
import tempfile
import os

GODOT = r'C:\tools\Godot\4.7.2\godot\Godot_v4.7.2-stable_win64_console.exe'
PROJECT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# Minimal SceneTree test script (Godot 4: -s scripts must extend SceneTree/MainLoop).
TEST_SCRIPT = '''
extends SceneTree

func _initialize():
	print("=== Testing SpriteFrames loading ===")
	var path = "res://assets/characters/survivor_sprite_frames.tres"
	var sprite_frames = load(path)
	print("SF_LOAD=", sprite_frames != null)
	if sprite_frames:
		print("SF_CLASS=", sprite_frames.get_class())
		var anims = sprite_frames.get_animation_names()
		print("SF_ANIMS=", anims.size())
		for anim in anims:
			print("SF_ANIM ", anim, " frames=", sprite_frames.get_frame_count(anim))
	print("=== Test complete ===")
	quit(0)
'''


def run_sprite_frames_check() -> subprocess.CompletedProcess:
    """Run the SpriteFrames load in Godot headless and return the process result."""
    with tempfile.NamedTemporaryFile(mode='w', suffix='.gd', delete=False,
                                    dir=os.path.join(PROJECT, 'scripts')) as f:
        f.write(TEST_SCRIPT)
        script_path = f.name
    try:
        return subprocess.run([
            GODOT,
            '--path', PROJECT,
            '--headless', '--script', script_path, '--quit-after', '120'
        ], capture_output=True, text=True, timeout=120)
    finally:
        os.unlink(script_path)


def test_sprite_frames_headless():
    result = run_sprite_frames_check()
    print(result.stdout)
    assert result.returncode == 0, result.stderr
    assert 'SF_LOAD=true' in result.stdout
    assert 'SF_ANIMS=' in result.stdout


if __name__ == '__main__':
    proc = run_sprite_frames_check()
    print(proc.stdout)
    ok = 'SF_LOAD=true' in proc.stdout and proc.returncode == 0
    print("RESULT:", "ALL PASS" if ok else "FAIL")
