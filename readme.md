# Pattern Trainer Plugin for Pac-Man #

Do you want to get good at the original arcade Pac-Man? The solution is here! 

The Pac-Man Trainer will help you to improve your Pac-Man skills.  It's an interactive
aid to learning the common patterns for completing boards - or helping you complete the
entire game.  
You follow an on-screen path through each board.  
To master the patterns, you must stay on track, with frame perfect accuracy, anticipating 
the turns and steering early.

Here's a video review by GenXGrownUp: https://www.youtube.com/watch?v=YXgzogIQPOc

There are different pattern sets to help you get to achieve your goals.  You may want
to reach the 9th Key at level 21 from which point all of the remaining boards play the
same.  You may want to complete the game by reaching the infamous split-screen at 
level 256.  You may want to achieve a "Perfect Pac-Man" score of 3,333,360 by eating 
every pellet, every bonus and every ghost possible.  You may just want a new PB!

![Pac-Man Trainer Plugin Demo](demo.gif)

The HUD shows information which can help during gameplay.  
On the left of the screen you will see the current level (e.g. "L. 001"),  the current
pattern (e.g. "P. 02"), and the current status (e.g. S. ACE).  The status will change 
with your timing against the recorded run: "ACE" while you stay within 1 frame of it, "OK"
at 2 frames and "BAD" at 3 or more.  It grades the worst timing of the current life,
because the ghosts react to where Pac-Man is: once you've been a few frames off they are
on different paths, and catching back up doesn't put them back.  It also shows "BAD" if
you stray off the path.  It is still possible to complete the board with a "BAD" status,
but the pattern no longer guarantees success and you should be more cautious.  
If you die then the pattern will automatically fail and you will see a blinking "FAIL" 
message.  You are on your own to complete the board.
The trainer also supports partial patterns.  For these,  you will be guided for a short
period before the path ends (or turns yellow). The HUD will display "F/S" (FREESTYLE), 
and you will be on your own to clear the remaining pellets.

This fork defaults to the Perfect NRC set for high-score practice. Press P2 to toggle between the available pattern sets.

At the start of each level, the trainer saves a replay point in MAME's save-state directory. Press **R** during play to reload the start of the current level. Press **S** to reload it in slow motion, at half speed, to learn the route's rhythm. The game, timing readout and note track all slow down together, so the frame counts still mean the same thing. **R** goes back to full speed. Press **H** to hide the path guide and test yourself without it. This keeps only the most recently started level's replay point for each Pac-Man ROM.

A panel to the right of the game shows how your timing compares with the recorded run, frame by frame. Press **K** to show or hide it. At the top, LED digits give how early or late you are in frames (F) and milliseconds (MS). A minus is early, a plus is late. The digits are green within one frame and red beyond that, and grey when you leave the recorded line. Below them is a note track with a lane for each direction. Each turn in the recorded run is a yellow arrow that falls onto the matching outlined arrow at the bottom, and turns green on the frame you need to press it. You get 1.5 seconds of warning. The outlined arrows light blue for the direction the recorded run is holding, and white for the direction you are holding. With the panel hidden, the timing shows as text in the top-right corner of the game. The path, ghost Pac-Man and panel all stay up while the game is paused.

The panel is a MAME layout, `artwork/pacman/default.lay` in this repository, written by `tools/make_layout.py`. Copy or link that `pacman` folder into your MAME `artwork` folder. Without it, everything else works and **K** reports that the layout is missing.

Press **G** to show the ghost Pac-Man, a see-through yellow square that moves along the path where the recorded run was on each frame. Stay on top of it to match the pattern's timing. If it's ahead of you, you're late. If it's behind, you're early. The ghost starts when you first move each level and hides after a death. Eating a ghost the recorded run didn't eat, or missing one it ate, leaves the ghost Pac-Man about a second out of step for the rest of the level. Press **B** to rewind or **R** to restart the level and try again.

Want to practise one level? Press **J** to pick a level, press it again to step to the next one, and it loads a moment after you stop pressing. The level starts come from `pactrainer/levels/`, saved while playing up through every level, so each level has its real difficulty (just changing the level number in memory leaves the game on the wrong difficulty). Press **R** afterwards to replay that level from its start. The saves are MAME save states, made with MAME 0.289, so they may not load in other MAME versions.

To find your problem spots, run `python3 tools/problem_spots.py` (add `--level 5` for one level). It reads the run logs and ranks the turns where your timing most often first slips 2 or more frames off the recording, and lists where you died.

Every level attempt is logged to `pactrainer/runs/`: one text file per attempt with Pac-Man's and the ghosts' positions, the directions held and the timing on every frame, plus rewinds, replays, deaths and level clears. A save state of the level start sits beside it. Files are deleted a day after they were written, when MAME next starts. They are handy for working out what went wrong in a run.

Missed a turn? Press **B** to step back. The trainer records a rewind point every half second during play and keeps the last 20 seconds. Each press goes back about half a second, then holds the game paused on that frame with the path and turn cue showing. Press **B** again to go further back, or press a direction to resume play heading that way (MAME's pause key, **F5** or **fn+F5** on a Mac, also works). Your trainer progress (path position and status) is restored along with the game. This needs no extra MAME options. MAME's own `-rewind` option only records while paused and single-stepping frames, so it can't be used to undo normal play.
    
### Pacstrats pattern set:
    Use only three patterns to clear boards 1 through 255 and get to the kill screen!
    Pattern 01 is used on boards 1 through 4
    Pattern 02 is used on boards 5 through 20
    Pattern 03 is used on boards 21 through 255
    All three patterns clear the entire board and get both prizes.

Pattern 02 is recorded separately for each board from 5 to 16 (`5_2.dat` ... `16_2.dat`), at each board's real speed, so the ghost Pac-Man and timing readout match the game. The original single recording ran at board 2-4 speed. Boards 2-4 of pattern 01 were also re-recorded: the originals drifted from the game after the first energizer. On board 17 the recording stops near the end and the path turns yellow (freestyle), because the route as recorded doesn't survive the last turns there. Boards 18-20 use the board 17 recording and have not been verified.

More information Pacstrats patterns in the video at:
	https://www.youtube.com/watch?v=wKQy8LTTzC4
	
    
### Killerclown pattern set:
    Uses 5 patterns but some of them are very similar so should be easier to learn.
    These patterns are robust until near the end of each board.  You may need to 
    freestyle to tidy up some remaining pellets on your own. 
    Pattern 01 is for board 1 only.  It's freestyle near the end if you prefer.
    Pattern 02 is for boards 2 through 4.  It's a slight variation from pattern 1.
    Pattern 03 if for boards 5 through 16 and 18.
    Pattern 04 is for boards 17, 19 and 20.  You'll need to freestyle near the end.
    Pattern 05 is for boards 21 through 255

More information about Killerclown's patterns is to be found at:
    https://www.mameworld.info/net/pacman/patterns.html


### Perfect NRC set:
    An advanced pattern set for attaining the Perfect Pacman score by NR Chapman
    There are 13 different patterns including the split-screen pattern.
	
	Patterns 01, 02, 03 and 04 are for boards 1, 2, 3 and 4 respectively.
	Pattern 05 is for boards 5, 7, 8 and 11.
	Pattern 06 is for board 6 only.
	Pattern 07 is for board 9, 12, 13, 15, 16 and 18.  Freestyling is necessary near the end.
	Pattern 08 is for board 10 only
	Pattern 09 is for board 14 only
	Pattern 10 is for board 17 only
	Pattern 11 is for boards 19 and 20
	Pattern 12 is for boards 21 to 255.  There is a safe spot if you need a rest.
	Pattern 13 is for board 256 (split-screen).  Freestyling to collect 9 hidden dots on each life.

    Archive web information can be found at
    https://web.archive.org/web/20061103090947/http://nrchapman.com/pacman/


![Perfect Pac-Man Pattern Demo](demo2.gif)


## Minimum start up arguments:

```mame pacman -plugin pactrainer```

Add `-w` to run in a window. From the MAME folder on macOS or Linux:

```./mame pacman -plugin pactrainer -w```

You don't need `-rewind`. The **B** step rewind works without it.

### Controls

| Key | Action |
|---|---|
| Arrow keys | Steer Pac-Man |
| **G** | Show or hide the ghost Pac-Man |
| **K** | Show or hide the timing and note track panel |
| **B** | Step back about half a second, press again to go further back |
| Any direction | Resume after a step back |
| **R** | Restart the current level (at full speed) |
| **S** | Restart the current level in slow motion (half speed); **R** returns to full speed |
| **H** | Show or hide the path guide |
| **J** | Jump to a level: press again to step to the next level, it loads when you stop |
| **2** (P2 start) | Switch pattern set |


Tested with latest MAME version

Compatible with all MAME versions from at least 0.196

  
## Installing and running
 
The Plugin is installed by copying the pactrainer folder into your MAME plugins folder.

The Plugin is run by adding `-plugin pactrainer` to your MAME arguments e.g.

```mame pacman -plugin pactrainer```  

Works with "pacman" and "puckman" roms only.


## Troubleshooting

#### How do I get the plugin to work with Launchbox?

 - Edit your PacMan game. Under Emulation, check the box to use custom command-line parameters. in the space below, add ```-plugin pactrainer```
 
 
#### How do I get the plugin to work with RetroPie?

 - In the RetroPie Setup menu, under Manage Packages,  under Experimental Packages, Install MAME via binary.  This is a more recent MAME which supports plugins.
 - Copy the pactrainer folder into /opt/retropie/emulators/mame/plugins
 - Obviously,  copy your pacman.zip into the new roms folder
 - Edit the plugin.ini file which can be found at /opt/retropie/configs/mame/plugin.ini to include an extra line, as below.  This enables the pactrainer plugin.
 
```
hiscore 1
pactrainer 1
```
 

## Thanks to

The MAMEdev team at
- https://docs.mamedev.org

Scott Lawrence (BleuLlama) for Pac-Man ROM Disassembly resources at
- https://github.com/BleuLlama/GameDocs/blob/master/disassemble/mspac.asm

Pacstrats for his excellent 3 pattern video at
- https://www.youtube.com/watch?v=wKQy8LTTzC4

Killerclown for his Pac-Man patterns and strategy guide at:
- https://www.mameworld.info/net/pacman/patterns.html

NR Chapman for his perfect Pac-Man guide at:
- https://web.archive.org/web/20061103090947/http://nrchapman.com/pacman/

Mr2Nut123 for his inspiration to create this trainer.  Good luck with your journey to the Pac-Man split-screen.
- https://www.twitch.tv/mr2nut123


## Feedback

Please send feedback to jon123wilson@hotmail.com

Jon