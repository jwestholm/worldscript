#!/usr/bin/env python3
"""Värdens fönster ovanpå WorldScript-fönstret, men bara där värden ritar (X11-fönsterform, libXext).

Skjutbanans pygame-fönster ligger annars under Godot-fönstret, och allt den ritar (skanningsranden, provhål)
syns inte. Med Overlay(window_id).start() hålls värdens fönster överst och formas till de rektanglar som
set_rects() ger (fönstrets bildpunkter); utanför dem syns Godot-fönstret och musen går igenom. stop() gör
fönstret helt och normalt igen. Bara X11 (Wayland: ok == False, inget händer). Bara ctypes, inga nya beroenden.
"""
from __future__ import annotations

import ctypes

_SHAPE_BOUNDING, _SHAPE_INPUT, _SHAPE_SET, _UNSORTED = 0, 2, 0, 0
_CLIENT_MESSAGE = 33
_SUBSTRUCTURE_MASK = (1 << 19) | (1 << 20)  # SubstructureNotify | SubstructureRedirect


class _Rect(ctypes.Structure):
    _fields_ = [("x", ctypes.c_short), ("y", ctypes.c_short), ("w", ctypes.c_ushort), ("h", ctypes.c_ushort)]


class _ClientMessage(ctypes.Structure):
    _fields_ = [("type", ctypes.c_int), ("serial", ctypes.c_ulong), ("send_event", ctypes.c_int),
                ("display", ctypes.c_void_p), ("window", ctypes.c_ulong), ("message_type", ctypes.c_ulong),
                ("format", ctypes.c_int), ("data", ctypes.c_long * 5)]


class _XEvent(ctypes.Union):
    _fields_ = [("xclient", _ClientMessage), ("pad", ctypes.c_long * 24)]


class Overlay:
    def __init__(self, window_id: int):
        self.window = ctypes.c_ulong(int(window_id))
        self.ok = False
        self._rects: tuple = (None,)
        try:
            self._x = ctypes.cdll.LoadLibrary("libX11.so.6")
            self._xext = ctypes.cdll.LoadLibrary("libXext.so.6")
            self._x.XOpenDisplay.restype = ctypes.c_void_p
            self._x.XInternAtom.restype = ctypes.c_ulong
            self._x.XDefaultRootWindow.restype = ctypes.c_ulong
            self._x.XDefaultRootWindow.argtypes = [ctypes.c_void_p]
            self._dpy = ctypes.c_void_p(self._x.XOpenDisplay(None))
            self.ok = bool(self._dpy.value)
        except OSError:
            self.ok = False

    def _above(self, on: bool) -> None:
        atom = lambda n: self._x.XInternAtom(self._dpy, n.encode(), False)
        ev = _XEvent()
        ev.xclient.type = _CLIENT_MESSAGE
        ev.xclient.send_event = 1
        ev.xclient.window = self.window
        ev.xclient.message_type = atom("_NET_WM_STATE")
        ev.xclient.format = 32
        ev.xclient.data[0] = 1 if on else 0  # _NET_WM_STATE_ADD / REMOVE
        ev.xclient.data[1] = atom("_NET_WM_STATE_ABOVE")
        ev.xclient.data[3] = 1
        root = ctypes.c_ulong(self._x.XDefaultRootWindow(self._dpy))
        self._x.XSendEvent(self._dpy, root, False, ctypes.c_long(_SUBSTRUCTURE_MASK), ctypes.byref(ev))
        self._x.XFlush(self._dpy)

    def raise_(self) -> None:
        """Överst igen. Godot-fönstret har också ABOVE, och i det lagret vinner det som höjdes sist: ett klick eller
        ett fokusbyte kan lägga Godot över randen (NATTRONDEN 1/1 2027: sena svep och referenskontroller mätte
        VHS-bilden i stället för randen). Anropas när en rand börjar."""
        if not self.ok:
            return
        self._above(True)
        atom = lambda n: self._x.XInternAtom(self._dpy, n.encode(), False)
        ev = _XEvent()                                  # _NET_RESTACK_WINDOW: överst (Above, ingen granne)
        ev.xclient.type = _CLIENT_MESSAGE
        ev.xclient.send_event = 1
        ev.xclient.window = self.window
        ev.xclient.message_type = atom("_NET_RESTACK_WINDOW")
        ev.xclient.format = 32
        ev.xclient.data[0] = 2                          # källa: pager/verktyg (fönsterhanteraren lyder)
        ev.xclient.data[1] = 0
        ev.xclient.data[2] = 0                          # Above
        root = ctypes.c_ulong(self._x.XDefaultRootWindow(self._dpy))
        self._x.XSendEvent(self._dpy, root, False, ctypes.c_long(_SUBSTRUCTURE_MASK), ctypes.byref(ev))
        self._x.XRaiseWindow(self._dpy, self.window)
        self._x.XFlush(self._dpy)

    def start(self) -> "Overlay":
        if self.ok:
            self.set_rects(())
            self._above(True)
        return self

    def set_rects(self, rects) -> None:
        """Synligt bara i dessa rektanglar (x, y, w, h i fönstrets bildpunkter); tom = bara hörnpunkten."""
        rects = tuple((int(x), int(y), int(w), int(h)) for x, y, w, h in rects if w > 0 and h > 0)
        if not rects:
            # en helt tom form svärtar hela fönstret i fönsterhanteraren (mutter, provat 2026-12-30): en bildpunkt i
            # fönstrets hörn (utanför spelytan) i stället
            rects = ((0, 0, 1, 1),)
        if not self.ok or rects == self._rects:
            return
        was_empty = self._rects in ((None,), ((0, 0, 1, 1),))
        self._rects = rects
        if was_empty and rects != ((0, 0, 1, 1),):
            self.raise_()                               # en rand (eller vit duk) börjar: se till att den syns
        arr = (_Rect * max(1, len(rects)))(*[_Rect(*r) for r in rects])
        for kind in (_SHAPE_BOUNDING, _SHAPE_INPUT):
            self._xext.XShapeCombineRectangles(self._dpy, self.window, kind, 0, 0, arr, len(rects), _SHAPE_SET,
                                               _UNSORTED)
        self._x.XFlush(self._dpy)

    def stop(self) -> None:
        if not self.ok:
            return
        for kind in (_SHAPE_BOUNDING, _SHAPE_INPUT):
            self._xext.XShapeCombineMask(self._dpy, self.window, kind, 0, 0, ctypes.c_ulong(0), _SHAPE_SET)
        self._above(False)
        self._x.XFlush(self._dpy)
        self._rects = (None,)
