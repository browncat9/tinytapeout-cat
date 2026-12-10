<!---

This file is used to generate your project datasheet. Please fill in the information below and delete any unused
sections.

You can also include images in this folder and reference them in the markdown. Each image must be less than
512 kb in size, and the combined size of all images must be less than 1 MB.
-->

## How it works
Digital DNA is an interactive audiovisual synthesizer that explores the relationship between genetic sequences, music and generative art. It generates a continuously rotating double helix, where each of its 16 rungs represents a musical note.

A custom combinational logic function generates a three-bit genetic code for each rung. This code determines its colour, musical pitch and position on the accompanying visual score. Five mutation inputs allow users to manipulate the sequence, producing 32 distinct genetic configurations.

As the sequencer progresses, the active rung is illuminated in white and its corresponding note is played through a pentatonic synthesizer.

The design generates graphics procedurally at 640 × 480 resolution using integer arithmetic, bit shifting and piecewise linear approximations of sinusoidal curves. A two-stage graphics pipeline processes each pixel while maintaining synchronisation between the visual and audio outputs.

The entire system operates through digital logic without requiring a CPU, external memory, framebuffer or software.

## How to test

1. Connect a TinyVGA PMOD to the dedicated output pins.
2. Connect the VGA output to a compatible monitor.
3. Connect uio[7] to a compatible audio amplifier or audio output circuit.
4. Set the clock frequency to 25 MHz.
5. Set all input switches to LOW.
6. Reset the project.
A rotating pink and cyan double helix should appear against a star-filled background. A white indicator will progress through the 16 rungs, playing a repeating musical sequence.

Toggle the dedicated input switches to interact with the design.

Input	Function
ui[0]	DNA mutation 0
ui[1]	DNA mutation 1
ui[2]	DNA mutation 2
ui[3]	DNA mutation 3
ui[4]	DNA mutation 4
ui[5]	Double the helix density
ui[6]	Double the animation speed and musical tempo
ui[7]	Pause animation and mute audio

Experiment with different combinations of mutation switches to discover new visual and musical patterns. Returning all switches to LOW restores the original genetic configuration.

## External hardware

External hardware
- Tiny Tapeout demo board
- TinyVGA PMOD
- VGA-compatible monitor
- VGA cable
- Compatible audio amplifier or audio output circuit connected to uio[7]
- Speaker or headphones connected through the audio circuit
- Eight onboard input switches
Audio hardware is optional for visual-only operation.
