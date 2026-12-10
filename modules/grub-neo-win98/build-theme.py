#!/usr/bin/env python3
"""Generate the Neo-Win98 GRUB2 theme (1920x1200) matching the SDDM Neo-Win98 aesthetic."""

import os
import sys
from PIL import Image, ImageDraw, ImageFont, ImageOps

W, H = 1920, 1200

# Window geometry (right-aligned, leaving the wallpaper subject clear on the left)
WIN_W = 580
WIN_H = 448
TASKBAR_H = 36
WIN_X = W - WIN_W - 88
WIN_Y = (H - TASKBAR_H - WIN_H) // 2 - 12

# Colors (authentic Windows 98 palette)
C_BG = (192, 192, 192)       # #c0c0c0
C_WHITE = (255, 255, 255)    # #ffffff
C_LIGHT = (223, 223, 223)    # #dfdfdf
C_DARK = (128, 128, 128)     # #808080
C_BLACK = (0, 0, 0)          # #000000
C_NAVY = (0, 0, 128)         # #000080
C_BLUE = (16, 132, 208)      # #1084d0
C_TEAL = (0, 128, 128)       # #008080
C_SUB = (216, 236, 248)      # #d8ecf8


def lerp_color(c1, c2, t):
    return tuple(int(round(a + (b - a) * t)) for a, b in zip(c1, c2))


def draw_h_gradient(draw, x, y, w, h, stops):
    for i in range(w):
        t = i / max(1, w - 1)
        # Find surrounding stops
        for idx in range(len(stops) - 1):
            p0, col0 = stops[idx]
            p1, col1 = stops[idx + 1]
            if p0 <= t <= p1:
                local_t = (t - p0) / max(1e-6, p1 - p0)
                col = lerp_color(col0, col1, local_t)
                draw.line([(x + i, y), (x + i, y + h - 1)], fill=col)
                break


def draw_bevel_outset(draw, x, y, w, h, double=True):
    x2, y2 = x + w - 1, y + h - 1
    if double:
        # Outer
        draw.line([(x, y), (x2, y)], fill=C_LIGHT)
        draw.line([(x, y), (x, y2)], fill=C_LIGHT)
        draw.line([(x, y2), (x2, y2)], fill=C_BLACK)
        draw.line([(x2, y), (x2, y2)], fill=C_BLACK)
        # Inner
        draw.line([(x + 1, y + 1), (x2 - 1, y + 1)], fill=C_WHITE)
        draw.line([(x + 1, y + 1), (x + 1, y2 - 1)], fill=C_WHITE)
        draw.line([(x + 1, y2 - 1), (x2 - 1, y2 - 1)], fill=C_DARK)
        draw.line([(x2 - 1, y + 1), (x2 - 1, y2 - 1)], fill=C_DARK)
    else:
        draw.line([(x, y), (x2, y)], fill=C_WHITE)
        draw.line([(x, y), (x, y2)], fill=C_WHITE)
        draw.line([(x, y2), (x2, y2)], fill=C_BLACK)
        draw.line([(x2, y), (x2, y2)], fill=C_BLACK)


def draw_bevel_inset(draw, x, y, w, h, double=True):
    x2, y2 = x + w - 1, y + h - 1
    if double:
        draw.line([(x, y), (x2, y)], fill=C_DARK)
        draw.line([(x, y), (x, y2)], fill=C_DARK)
        draw.line([(x, y2), (x2, y2)], fill=C_WHITE)
        draw.line([(x2, y), (x2, y2)], fill=C_WHITE)
        draw.line([(x + 1, y + 1), (x2 - 1, y + 1)], fill=C_BLACK)
        draw.line([(x + 1, y + 1), (x + 1, y2 - 1)], fill=C_BLACK)
        draw.line([(x + 1, y2 - 1), (x2 - 1, y2 - 1)], fill=C_LIGHT)
        draw.line([(x2 - 1, y + 1), (x2 - 1, y2 - 1)], fill=C_LIGHT)
    else:
        draw.line([(x, y), (x2, y)], fill=C_DARK)
        draw.line([(x, y), (x, y2)], fill=C_DARK)
        draw.line([(x, y2), (x2, y2)], fill=C_WHITE)
        draw.line([(x2, y), (x2, y2)], fill=C_WHITE)


def draw_button(draw, x, y, w, h, label, font):
    draw.rectangle([x, y, x + w - 1, y + h - 1], fill=C_BG)
    draw_bevel_outset(draw, x, y, w, h, double=True)
    bbox = draw.textbbox((0, 0), label, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = x + (w - tw) // 2 - bbox[0]
    ty = y + (h - th) // 2 - bbox[1]
    draw.text((tx, ty), label, font=font, fill=C_BLACK)


def save_solid(path, w, h, color):
    Image.new("RGBA", (w, h), color).save(path)


def build(wallpaper_path, font_path, out_dir):
    os.makedirs(out_dir, exist_ok=True)

    # Load fonts
    f_title = ImageFont.truetype(font_path, 15)
    f_banner_big = ImageFont.truetype(font_path, 24)
    f_banner_sub = ImageFont.truetype(font_path, 13)
    f_body = ImageFont.truetype(font_path, 14)
    f_small = ImageFont.truetype(font_path, 13)

    # 1. Base wallpaper (1920x1200 aspect-cropped)
    wp = Image.open(wallpaper_path).convert("RGBA")
    bg = ImageOps.fit(wp, (W, H), method=Image.Resampling.LANCZOS)

    # 2. Crisp drop shadow behind the Win98 window
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sdraw = ImageDraw.Draw(shadow)
    sdraw.rectangle(
        [WIN_X + 5, WIN_Y + 5, WIN_X + WIN_W + 4, WIN_Y + WIN_H + 4],
        fill=(0, 0, 0, 95),
    )
    bg = Image.alpha_composite(bg, shadow).convert("RGB")
    draw = ImageDraw.Draw(bg)

    # 3. Window body
    draw.rectangle([WIN_X, WIN_Y, WIN_X + WIN_W - 1, WIN_Y + WIN_H - 1], fill=C_BG)
    draw_bevel_outset(draw, WIN_X, WIN_Y, WIN_W, WIN_H, double=True)

    # 4. Title bar
    tb_x, tb_y, tb_w, tb_h = WIN_X + 4, WIN_Y + 4, WIN_W - 8, 26
    draw_h_gradient(draw, tb_x, tb_y, tb_w, tb_h, [(0.0, C_NAVY), (1.0, C_BLUE)])
    draw.text((tb_x + 10, tb_y + 5), "NixOS Boot Manager", font=f_title, fill=C_WHITE)
    draw_button(draw, tb_x + tb_w - 42, tb_y + 4, 18, 18, "?", f_small)
    draw_button(draw, tb_x + tb_w - 22, tb_y + 4, 18, 18, "x", f_small)

    # 5. Retro Windows 98/2000 banner
    bn_x, bn_y, bn_w, bn_h = WIN_X + 4, tb_y + tb_h + 2, WIN_W - 8, 66
    draw_h_gradient(
        draw,
        bn_x,
        bn_y,
        bn_w,
        bn_h - 3,
        [(0.0, C_NAVY), (0.55, (10, 76, 138)), (1.0, C_TEAL)],
    )
    draw_h_gradient(
        draw,
        bn_x,
        bn_y + bn_h - 3,
        bn_w,
        3,
        [(0.0, C_BLUE), (0.5, C_WHITE), (1.0, (0, 160, 160))],
    )
    draw.text((bn_x + 18, bn_y + 10), "NixOS", font=f_banner_big, fill=C_WHITE)
    draw.text((bn_x + 18, bn_y + 40), "Neo-Win98 Bootloader", font=f_banner_sub, fill=C_SUB)

    # 6. Instruction line
    body_x = WIN_X + 16
    body_w = WIN_W - 32
    instr_y = bn_y + bn_h + 12
    draw.text(
        (body_x, instr_y),
        "Select an operating system to start:",
        font=f_body,
        fill=C_BLACK,
    )

    # 7. Sunken white listbox frame (GRUB boot_menu renders inside this box)
    box_x = body_x
    box_y = instr_y + 26
    box_w = body_w
    box_h = 228
    draw.rectangle([box_x, box_y, box_x + box_w - 1, box_y + box_h - 1], fill=C_WHITE)
    draw_bevel_inset(draw, box_x, box_y, box_w, box_h, double=True)

    # 8. Classic 3D horizontal divider
    div_y = box_y + box_h + 12
    draw.line([(body_x, div_y), (body_x + body_w - 1, div_y)], fill=C_DARK)
    draw.line([(body_x, div_y + 1), (body_x + body_w - 1, div_y + 1)], fill=C_WHITE)

    # 9. Progress bar geometry (GRUB progress_bar renders here)
    pb_x = body_x
    pb_y = div_y + 12
    pb_w = body_w
    pb_h = 28

    # 10. Classic bottom Win98 Taskbar
    t_y = H - TASKBAR_H
    draw.rectangle([0, t_y, W - 1, H - 1], fill=C_BG)
    draw.line([(0, t_y), (W - 1, t_y)], fill=C_LIGHT)
    draw.line([(0, t_y + 1), (W - 1, t_y + 1)], fill=C_WHITE)

    # Start-style decorative badge on left
    draw_button(draw, 6, t_y + 5, 112, 26, "NixOS 98", f_body)

    # Vertical taskbar separator
    draw.line([(126, t_y + 6), (126, H - 6)], fill=C_DARK)
    draw.line([(127, t_y + 6), (127, H - 6)], fill=C_WHITE)

    # Sunken system tray on right with key hints
    hints = "Up/Down: Select  |  Enter: Boot  |  E: Edit  |  C: Console"
    hbbox = draw.textbbox((0, 0), hints, font=f_small)
    hw = hbbox[2] - hbbox[0]
    tray_w = hw + 24
    tray_x = W - tray_w - 6
    tray_y = t_y + 5
    tray_h = 26
    draw_bevel_inset(draw, tray_x, tray_y, tray_w, tray_h, double=False)
    draw.text((tray_x + 12, tray_y + 6), hints, font=f_small, fill=C_BLACK)

    bg.save(os.path.join(out_dir, "background.png"), "PNG")

    # 11. Selection bar pixmaps for GRUB boot_menu (#000080 navy)
    save_solid(os.path.join(out_dir, "select_c.png"), 8, 28, (*C_NAVY, 255))
    save_solid(os.path.join(out_dir, "select_w.png"), 4, 28, (*C_NAVY, 255))
    save_solid(os.path.join(out_dir, "select_e.png"), 4, 28, (*C_NAVY, 255))

    # 12. Progress bar 9-slice (inset 3D trough + navy highlight)
    save_solid(os.path.join(out_dir, "bar_c.png"), 4, 4, (*C_WHITE, 255))
    save_solid(os.path.join(out_dir, "bar_n.png"), 4, 2, (*C_DARK, 255))
    save_solid(os.path.join(out_dir, "bar_w.png"), 2, 4, (*C_DARK, 255))
    save_solid(os.path.join(out_dir, "bar_s.png"), 4, 2, (*C_WHITE, 255))
    save_solid(os.path.join(out_dir, "bar_e.png"), 2, 4, (*C_WHITE, 255))
    save_solid(os.path.join(out_dir, "bar_nw.png"), 2, 2, (*C_DARK, 255))
    save_solid(os.path.join(out_dir, "bar_ne.png"), 2, 2, (*C_DARK, 255))
    save_solid(os.path.join(out_dir, "bar_sw.png"), 2, 2, (*C_WHITE, 255))
    save_solid(os.path.join(out_dir, "bar_se.png"), 2, 2, (*C_WHITE, 255))

    save_solid(os.path.join(out_dir, "tick_c.png"), 4, 4, (*C_NAVY, 255))

    # 13. GRUB2 theme.txt with pixel-exact coordinates
    menu_x = box_x + 6
    menu_y = box_y + 6
    menu_w = box_w - 12
    menu_h = box_h - 12

    theme_txt = f"""# Neo-Win98 GRUB2 Theme (1920x1200)
title-text: ""
desktop-image: "background.png"
desktop-color: "#008080"
terminal-font: "DepartureMono Nerd Font Regular 14"
terminal-box: "bar_*.png"
terminal-left: "10%"
terminal-top: "10%"
terminal-width: "80%"
terminal-height: "80%"

+ boot_menu {{
    left = {menu_x}
    top = {menu_y}
    width = {menu_w}
    height = {menu_h}
    item_font = "DepartureMono Nerd Font Regular 16"
    item_color = "#000000"
    selected_item_color = "#ffffff"
    selected_item_pixmap_style = "select_*.png"
    item_height = 30
    item_padding = 8
    item_spacing = 4
    icon_width = 0
    icon_height = 0
    item_icon_space = 0
    scrollbar = true
    scrollbar_width = 14
    scrollbar_thumb = "select_c.png"
}}

+ progress_bar {{
    id = "__timeout__"
    left = {pb_x}
    top = {pb_y}
    width = {pb_w}
    height = {pb_h}
    font = "DepartureMono Nerd Font Regular 14"
    text_color = "#000000"
    bar_style = "bar_*.png"
    highlight_style = "tick_*.png"
    text = "@TIMEOUT_NOTIFICATION_SHORT@"
}}
"""
    with open(os.path.join(out_dir, "theme.txt"), "w", encoding="utf-8") as f:
        f.write(theme_txt)


if __name__ == "__main__":
    if len(sys.argv) != 4:
        print(f"Usage: {sys.argv[0]} <wallpaper> <font.otf> <out_dir>", file=sys.stderr)
        sys.exit(1)
    build(sys.argv[1], sys.argv[2], sys.argv[3])
