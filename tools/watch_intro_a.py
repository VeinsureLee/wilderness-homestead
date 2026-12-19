"""Standalone desktop viewer for Route A (native Python pixel-art intro cards).

Run directly without launching Godot or modifying game assets:
    python tools/watch_intro_a.py

Controls:
  Left Click / Space / Enter / Right / D : Reveal full text -> Next card
  Left / A                               : Previous card
  R                                      : Replay from Card 1
  Esc                                    : Close viewer
"""
from __future__ import annotations

import math
import random
import sys
import tkinter as tk
from pathlib import Path
from PIL import Image, ImageTk

TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

import intro_art_a  # noqa: E402

VIEW_W, VIEW_H = 768, 432
FPS_MS = 33  # ~30 fps smooth standalone animation


class IntroRouteAPlayer:
    def __init__(self, root: tk.Tk) -> None:
        self.root = root
        self.root.title("《裂雾群岛漂流录》序章图文卡 · 路线 A 原生像素画独立预览")
        self.root.geometry("880x650")
        self.root.minsize(840, 620)
        self.root.configure(bg="#141b29")

        # Ensure PNG cards exist (generate on demand)
        out_dir = intro_art_a.OUT_DIR
        if not all((out_dir / m["file"]).exists() for m in intro_art_a.CARDS_META):
            intro_art_a.generate_all()

        self.cards = intro_art_a.CARDS_META
        self.base_images: list[Image.Image] = [
            Image.open(out_dir / m["file"]).convert("RGB") for m in self.cards
        ]
        # Pre-scale cleanly at nearest-neighbor slightly larger than viewport for crisp pan
        self.scaled_images: list[ImageTk.PhotoImage] = [
            ImageTk.PhotoImage(im.resize((816, 459), Image.Resampling.NEAREST))
            for im in self.base_images
        ]

        self.idx = 0
        self.elapsed = 0.0
        self.reveal = 0.0
        self.finished = False
        self.particles: list[dict] = []

        self._build_ui()
        self._bind_events()
        self._show_card(0)
        self._tick()

    def _build_ui(self) -> None:
        self.outer = tk.Frame(self.root, bg="#141b29")
        self.outer.pack(fill="both", expand=True)

        # Warm wood-brown & gold storybook frame matching the game's UI
        self.border = tk.Frame(self.outer, bg="#e8b25d", padx=3, pady=3)
        self.border.place(relx=0.5, rely=0.5, anchor="center")

        self.frame = tk.Frame(self.border, bg="#33211c", padx=18, pady=14)
        self.frame.pack()

        # Header
        header = tk.Frame(self.frame, bg="#33211c")
        header.pack(fill="x", pady=(0, 10))

        self.chapter_lbl = tk.Label(
            header, text="", bg="#33211c", fg="#ffe082",
            font=("Microsoft YaHei UI", 13, "bold"),
        )
        self.chapter_lbl.pack(side="left")

        tag = tk.Label(
            header, text="路线 A · 480×270 原生 Python 像素画",
            bg="#473028", fg="#d9c3a3", padx=8, pady=2,
            font=("Microsoft YaHei UI", 9),
        )
        tag.pack(side="left", padx=(10, 0))

        quit_btn = tk.Button(
            header, text="关闭 [Esc]", command=self.root.destroy,
            bg="#3a2b25", fg="#fff0d1", activebackground="#543d33",
            activeforeground="#fff0d1", relief="solid", bd=1,
            padx=10, pady=2, font=("Microsoft YaHei UI", 9), cursor="hand2",
        )
        quit_btn.pack(side="right")

        replay_btn = tk.Button(
            header, text="重播 [R]", command=lambda: self._show_card(0),
            bg="#3a2b25", fg="#fff0d1", activebackground="#543d33",
            activeforeground="#fff0d1", relief="solid", bd=1,
            padx=10, pady=2, font=("Microsoft YaHei UI", 9), cursor="hand2",
        )
        replay_btn.pack(side="right", padx=(0, 8))

        # 16:9 pixel viewport
        art_wrap = tk.Frame(self.frame, bg="#e8b25d", padx=2, pady=2)
        art_wrap.pack()
        self.canvas = tk.Canvas(
            art_wrap, width=VIEW_W, height=VIEW_H,
            bg="#0e121c", highlightthickness=0, cursor="hand2",
        )
        self.canvas.pack()

        # Storybook text box
        txt_wrap = tk.Frame(self.frame, bg="#a87442", padx=2, pady=2)
        txt_wrap.pack(fill="x", pady=(10, 10))
        self.text_lbl = tk.Label(
            txt_wrap, text="", bg="#1f1512", fg="#fff4db",
            width=62, height=3, justify="center", wraplength=730,
            font=("Microsoft YaHei UI", 12), cursor="hand2",
        )
        self.text_lbl.pack(fill="x")

        # Footer controls
        footer = tk.Frame(self.frame, bg="#33211c")
        footer.pack(fill="x")

        self.prev_btn = tk.Button(
            footer, text="← 上一页", command=self._go_prev,
            bg="#3a2b25", fg="#fff0d1", activebackground="#543d33",
            activeforeground="#fff0d1", relief="solid", bd=1,
            width=12, pady=4, font=("Microsoft YaHei UI", 10), cursor="hand2",
        )
        self.prev_btn.pack(side="left")

        self.dots_canvas = tk.Canvas(
            footer, width=140, height=28, bg="#33211c", highlightthickness=0,
        )
        self.dots_canvas.pack(side="left", expand=True)

        self.next_btn = tk.Button(
            footer, text="下一页 [空格 / 点击] →", command=self._advance,
            bg="#5c3a25", fg="#fff4db", activebackground="#7d4f32",
            activeforeground="#fff4db", relief="solid", bd=1,
            width=22, pady=4, font=("Microsoft YaHei UI", 10, "bold"), cursor="hand2",
        )
        self.next_btn.pack(side="right")

    def _bind_events(self) -> None:
        self.canvas.bind("<Button-1>", lambda _e: self._advance())
        self.text_lbl.bind("<Button-1>", lambda _e: self._advance())
        self.root.bind("<space>", lambda _e: self._advance())
        self.root.bind("<Return>", lambda _e: self._advance())
        self.root.bind("<Right>", lambda _e: self._advance())
        self.root.bind("d", lambda _e: self._advance())
        self.root.bind("<Left>", lambda _e: self._go_prev())
        self.root.bind("a", lambda _e: self._go_prev())
        self.root.bind("r", lambda _e: self._show_card(0))
        self.root.bind("<Escape>", lambda _e: self.root.destroy())

    def _seed_particles(self, fx: str) -> None:
        rng = random.Random(550 + self.idx * 71)
        count = 22 if fx == "vortex" else 14
        self.particles = [
            {
                "x": rng.uniform(0, VIEW_W),
                "y": rng.uniform(0, VIEW_H),
                "vx": rng.uniform(-14, 18),
                "vy": rng.uniform(-18, -6) if fx == "vortex" else rng.uniform(-7, 6),
                "s": rng.randint(2, 4),
                "p": rng.uniform(0, math.tau),
            }
            for _ in range(count)
        ]

    def _show_card(self, i: int) -> None:
        self.finished = False
        self.idx = max(0, min(len(self.cards) - 1, i))
        self.elapsed = 0.0
        self.reveal = 0.0
        card = self.cards[self.idx]

        self.root.configure(bg=card["bg"])
        self.outer.configure(bg=card["bg"])
        self.chapter_lbl.configure(
            text=f"{card['chapter']}   ·   {card['title']}",
            fg=card["accent"],
        )
        self.text_lbl.configure(text="")
        self.prev_btn.configure(state="disabled" if self.idx == 0 else "normal")
        if self.idx == len(self.cards) - 1:
            self.next_btn.configure(text="踏上翠汐初岛 [空格]", bg="#2f6848", activebackground="#438961")
        else:
            self.next_btn.configure(text="下一页 [空格 / 点击] →", bg="#5c3a25", activebackground="#7d4f32")

        self._seed_particles(card["fx"])
        self._draw_dots()

    def _draw_dots(self) -> None:
        self.dots_canvas.delete("all")
        n = len(self.cards)
        gap = 24
        start_x = (140 - (n - 1) * gap) / 2
        cy = 14
        for i in range(n):
            cx = start_x + i * gap
            if i == self.idx:
                self.dots_canvas.create_rectangle(cx - 10, cy - 4, cx + 10, cy + 4, fill="#ffe082", outline="")
            elif i < self.idx:
                self.dots_canvas.create_oval(cx - 4, cy - 4, cx + 4, cy + 4, fill="#c89852", outline="")
            else:
                self.dots_canvas.create_oval(cx - 4, cy - 4, cx + 4, cy + 4, fill="#5e473c", outline="")

    def _go_prev(self) -> None:
        if self.finished:
            self._show_card(len(self.cards) - 1)
        elif self.idx > 0:
            self._show_card(self.idx - 1)

    def _advance(self) -> None:
        if self.finished:
            self._show_card(0)
            return
        full = self.cards[self.idx]["text"]
        if self.reveal < len(full):
            self.reveal = float(len(full))
            self.text_lbl.configure(text=full)
            return
        if self.idx < len(self.cards) - 1:
            self._show_card(self.idx + 1)
        else:
            self.finished = True
            self.canvas.delete("all")
            self.canvas.create_rectangle(0, 0, VIEW_W, VIEW_H, fill="#faf0d1", outline="")
            self.canvas.create_text(
                VIEW_W // 2, VIEW_H // 2 - 20,
                text="翠 汐 初 岛 · 第 1 天 清 晨",
                fill="#3d2520", font=("Microsoft YaHei UI", 20, "bold"),
            )
            self.canvas.create_text(
                VIEW_W // 2, VIEW_H // 2 + 22,
                text="序章演示结束（路线 A 原生 Python 像素画）\n按空格或点击画面可再看一遍，按 Esc 退出",
                fill="#6b4a3d", justify="center", font=("Microsoft YaHei UI", 11),
            )
            self.text_lbl.configure(text="欢迎来到翠汐初岛！（本预览未改动游戏内部文件）")
            self.next_btn.configure(text="再看一遍 [空格]", bg="#2f6848", activebackground="#438961")

    def _tick(self) -> None:
        dt = FPS_MS / 1000.0
        if not self.finished:
            self.elapsed += dt
            card = self.cards[self.idx]
            full = card["text"]
            if self.reveal < len(full):
                self.reveal = min(float(len(full)), self.reveal + dt * 28.0)
                self.text_lbl.configure(text=full[: int(self.reveal)])

            self.canvas.delete("all")
            # Gentle pan across the pre-scaled 816x459 nearest-neighbor image
            prog = min(1.0, self.elapsed / 12.0)
            px = card["pan_from"][0] + (card["pan_to"][0] - card["pan_from"][0]) * prog
            py = card["pan_from"][1] + (card["pan_to"][1] - card["pan_from"][1]) * prog
            ox = round((VIEW_W - 816) * 0.5 + px)
            oy = round((VIEW_H - 459) * 0.5 + py)
            self.canvas.create_image(ox, oy, anchor="nw", image=self.scaled_images[self.idx])

            fx = card["fx"]
            pcol = "#d89eff" if fx == "vortex" else "#ffe89e" if fx == "dawn" else "#b8dcff" if fx == "harbor" else "#fff8e0"
            for p in self.particles:
                if fx == "vortex":
                    dx, dy = p["x"] - 360.0, p["y"] - 252.0
                    ang = math.atan2(dy, dx) + dt * 0.35
                    dist = max(20.0, math.hypot(dx, dy) - dt * 8.0)
                    p["x"] = 360.0 + math.cos(ang) * dist
                    p["y"] = 252.0 + math.sin(ang) * dist
                    if dist <= 24.0:
                        p["x"] = (p["x"] + 280.0) % VIEW_W
                        p["y"] = (p["y"] + 190.0) % VIEW_H
                else:
                    p["x"] = (p["x"] + p["vx"] * dt) % VIEW_W
                    p["y"] = (p["y"] + p["vy"] * dt) % VIEW_H
                if math.sin(self.elapsed * 2.5 + p["p"]) > -0.35:
                    x0, y0, s = round(p["x"]), round(p["y"]), p["s"]
                    self.canvas.create_rectangle(x0, y0, x0 + s, y0 + s, fill=pcol, outline="")

            # Subtle storm shimmer line flash on Card 2
            if fx == "vortex" and ((0.40 < self.elapsed < 0.56) or (3.60 < self.elapsed < 3.72)):
                self.canvas.create_rectangle(0, 0, VIEW_W, VIEW_H, fill="#d49cff", stipple="gray25", outline="")

            # Gliding pixel seagulls on Card 4
            if fx == "horizon":
                for b in range(3):
                    bx = round(((110 + b * 200 + self.elapsed * (18 + b * 3)) % (VIEW_W + 40)) - 20)
                    by = round(66 + b * 18 + math.sin(self.elapsed * 2.0 + b) * 5)
                    w = round(2 + math.sin(self.elapsed * 5.2 + b * 1.6) * 2)
                    self.canvas.create_rectangle(bx - 5, by - w, bx - 2, by - w + 2, fill="#fffdf5", outline="")
                    self.canvas.create_rectangle(bx - 2, by, bx + 2, by + 2, fill="#fffdf5", outline="")
                    self.canvas.create_rectangle(bx + 2, by - w, bx + 5, by - w + 2, fill="#fffdf5", outline="")

        self.root.after(FPS_MS, self._tick)


def main() -> None:
    root = tk.Tk()
    IntroRouteAPlayer(root)
    root.mainloop()


if __name__ == "__main__":
    main()
