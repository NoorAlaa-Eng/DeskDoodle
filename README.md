# DeskDoodle

![DeskDoodle: draw, write and keep your to-do list on your Windows desktop](banner.png)

Draw and write directly on your Windows desktop. It is one small file, with nothing to install.

I made this to keep my to-do list on my desktop, where I always see it.

Your drawing stays on the desktop behind your windows, and it comes back the next time you open the tool.

## How to use it

1. Download `DeskDoodle.cmd`.
2. Double-click it. A small block appears at the top of the screen.
3. Hold the left mouse button and draw.

A black window may flash for a moment when it starts. Windows may also warn you because the file was downloaded. You can right-click the file and choose **Edit** to read all of the code first.

## The buttons

| Button | What it does |
| --- | --- |
| Mouse | Use the computer normally (or press **Esc**) |
| Pencil | Draw. Press it to show the colors and the size slider |
| Eraser | Touch a line or some text to remove it |
| Round arrow | Turn the block vertical or horizontal |
| Red X | Close. Your drawing is saved |
| Three dots | Write, Move, Undo and Clear |

- **Move the block:** drag its dark edge.
- **Resize the block:** drag the diagonal lines at its end.
- **Move or resize a drawing:** choose **Move**, then drag it or pull its handles.
- **Resize text:** choose **Move**, then scroll the mouse wheel over the text.

## Open it when Windows starts

Press **Windows + R**, type `shell:startup`, press Enter, and copy the file into the folder that opens.

## Where drawings are saved

Everything stays on your computer, in `%APPDATA%\DesktopPaint`. To remove the tool completely, delete that folder and `DeskDoodle.cmd`.

## Built with

PowerShell and WPF, which are already part of Windows 10 and 11.
