"""Builds assets/fonts/TNDiceIcons.ttf and lib/common/app_icons.dart.

    npm i @phosphor-icons/core @iconify-json/game-icons
    pip install fonttools skia-pathops picosvg
    python build_icons.py <folder with node_modules>

Icons with two tones are two glyphs: the drawing, and the tinted area that goes behind it.
"""
import json
import pathlib
import re
import sys

import pathops
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from picosvg.svg import SVG

HERE = pathlib.Path(__file__).parent
APP = HERE.parent.parent
MODULES = pathlib.Path(sys.argv[1]) / 'node_modules'
GAME_ICONS = json.loads((MODULES / '@iconify-json/game-icons/icons.json').read_text())['icons']
UNITS = 1000

# The icon in the app: g: game-icons.net, p: Phosphor in two tones, b: Phosphor bold, c: our own
ICONS = {
    # Places
    'community': 'c:tavern_die', 'games': 'g:locked-chest', 'plays': 'g:rolling-dices',
    'allPlayers': 'c:four_players', 'hot': 'g:flame', 'profile': 'p:user-circle',
    'friendsGames': 'g:shaking-hands', 'wishlist': 'g:present', 'expansions': 'p:puzzle-piece',
    'whatToPlay': 'g:crystal-ball', 'recap': 'g:scroll-unfurled', 'whoStarts': 'p:hand-tap',
    'scan': 'p:scan', 'missingOnBgg': 'g:cloud-upload', 'info': 'g:info', 'settings': 'g:cog',
    'home': 'g:house', 'homeOutlined': 'p:house', 'online': 'p:globe-hemisphere-west',
    'emptyChest': 'g:open-chest',
    # Plays and statistics
    'play': 'g:dice-twenty-faces-twenty', 'trophy': 'g:trophy', 'crown': 'g:crown',
    'ranking': 'g:podium', 'statistics': 'g:histogram', 'trend': 'p:chart-line-up',
    'compare': 'c:compare', 'move': 'p:arrows-left-right', 'history': 'p:clock-counter-clockwise',
    'duration': 'g:hourglass', 'stopwatch': 'g:stopwatch', 'complexity': 'p:scales',
    'coop': 'p:handshake', 'shuffle': 'p:shuffle', 'spin': 'p:arrows-clockwise',
    'note': 'g:quill-ink', 'comment': 'p:chat-text', 'forum': 'p:chats', 'players': 'p:users',
    'player': 'p:user', 'duel': 'g:tabletop-players', 'average': 'p:calculator',
    'worst': 'p:thumbs-down', 'votes': 'p:thumbs-up', 'rank': 'b:hash', 'age': 'p:cake',
    'differentGames': 'p:checkerboard', 'star': 'p:star', 'music': 'p:music-note',
    # Tables
    'table': 'g:round-table', 'calendar': 'g:calendar', 'cancelledDate': 'p:calendar-x',
    'place': 'g:position-marker', 'invite': 'p:user-plus', 'inviteFriend': 'p:user-circle-plus',
    'thatIsMe': 'p:user-check', 'account': 'p:user-gear', 'signIn': 'p:sign-in',
    'closed': 'g:padlock', 'hidden': 'p:eye-slash', 'code': 'g:key', 'photos': 'p:images',
    'photo': 'p:image', 'brokenPhoto': 'p:image-broken', 'video': 'g:film-projector',
    'camera': 'g:photo-camera', 'phone': 'p:device-mobile',
    # Buttons
    'add': 'p:plus-circle', 'addToGames': 'p:stack-plus', 'remove': 'p:minus-circle',
    'edit': 'g:quill', 'save': 'g:save', 'delete': 'g:trash-can', 'share': 'g:share',
    'refresh': 'p:arrows-clockwise', 'restore': 'p:arrow-counter-clockwise', 'close': 'p:x-circle',
    'check': 'g:check-mark', 'download': 'g:save-arrow', 'archive': 'p:archive',
    'copy': 'p:copy', 'paste': 'p:clipboard-text', 'sort': 'p:sort-ascending',
    'help': 'p:question', 'search': 'p:magnifying-glass', 'filter': 'p:funnel',
    'filterActive': 'f:funnel', 'filters': 'p:sliders-horizontal', 'error': 'p:warning-circle',
    'sad': 'p:smiley-sad', 'openOutside': 'p:arrow-square-out', 'stop': 'p:stop',
    'undo': 'b:arrow-u-up-left', 'backspace': 'p:backspace', 'order': 'b:list-numbers',
    'dragHandle': 'b:dots-six', 'menu': 'b:list', 'back': 'b:arrow-left', 'next': 'b:caret-right',
    'dropDown': 'f:caret-down', 'dropUp': 'f:caret-up', 'fold': 'b:caret-up',
    'checked': 'f:check-square', 'unchecked': 'r:square', 'picked': 'f:radio-button',
    'notPicked': 'r:circle', 'gameShelf': 'c:game_shelf', 'pause': 'f:pause', 'resume': 'f:play',
    # News
    'notifications': 'p:bell', 'update': 'p:arrow-circle-up', 'gift': 'p:sparkle',
}
# Some drawings are too large or too small next to the other ones
SCALES = {'next': 0.72, 'dropDown': 0.72, 'dropUp': 0.72, 'fold': 0.72, 'crown': 1.2, 'back': 0.9,
          'menu': 0.95, 'community': 1.04, 'plays': 1.0}
FOLDERS = {'p': 'duotone', 'b': 'bold', 'f': 'fill', 'r': 'regular'}


def source_of(reference):
    """The drawing and how much of its square it should fill."""
    kind, name = reference.split(':')
    if kind == 'g':
        return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512">{GAME_ICONS[name]["body"]}</svg>', 0.92
    if kind == 'c':
        return (HERE / f'{name}.svg').read_text(), 1.0
    suffix = '' if kind == 'r' else f'-{FOLDERS[kind]}'
    file = MODULES / f'@phosphor-icons/core/assets/{FOLDERS[kind]}/{name}{suffix}.svg'
    return file.read_text(), 1.08


def layers_of(reference):
    text, scale = source_of(reference)
    svg = SVG.fromstring(text.replace('currentColor', 'black')).topicosvg()
    size = svg.view_box().w
    layers = [pathops.Path(), pathops.Path()]
    for shape in svg.shapes():
        path = pathops.Path()
        pen = path.getPen()
        SVGPathPen(shape, pen)
        path.simplify(fix_winding=True, keep_starting_points=False)
        layers[1 if shape.opacity < 0.9 or shape.fill_opacity < 0.9 else 0].addPath(path)
    for layer in layers:
        layer.simplify(fix_winding=True, keep_starting_points=False)
    # The tinted area stops where the drawing begins, both together would be too bright
    return layers, size, scale


def SVGPathPen(shape, pen):
    from fontTools.svgLib.path import parse_path
    parse_path(shape.as_path().d, pen)


def glyph_of(path, size, scale):
    pen = TTGlyphPen(None)
    k = UNITS / size * scale
    margin = (UNITS - UNITS * scale) / 2
    # Fonts have their origin at the bottom
    path.draw(TransformPen(Cu2QuPen(pen, 1.0, reverse_direction=True), (k, 0, 0, -k, margin, UNITS - margin)))
    return pen.glyph()


glyphs, cmap, dart, tints = {'.notdef': TTGlyphPen(None).glyph()}, {}, [], []
for index, (name, reference) in enumerate(ICONS.items()):
    (drawing, tint), size, scale = layers_of(reference)
    scale = SCALES.get(name, scale)
    code = 0xE000 + index
    glyphs[name] = glyph_of(drawing, size, scale)
    cmap[code] = name
    dart.append(f"  static const IconData {name} = IconData(0x{code:x}, fontFamily: _fontFamily);")
    if tint.area:
        glyphs[f'{name}.tint'] = glyph_of(tint, size, scale)
        cmap[code + 0x400] = f'{name}.tint'
        tints.append(f"    {name}: const IconData(0x{code + 0x400:x}, fontFamily: _fontFamily),")

builder = FontBuilder(UNITS, isTTF=True)
builder.setupGlyphOrder(list(glyphs))
builder.setupCharacterMap(cmap)
builder.setupGlyf(glyphs)
builder.setupHorizontalMetrics({name: (UNITS, builder.font['glyf'][name].xMin if builder.font['glyf'][name].numberOfContours else 0) for name in glyphs})
builder.setupHorizontalHeader(ascent=UNITS, descent=0)
builder.setupNameTable({'familyName': 'TNDiceIcons', 'styleName': 'Regular'})
builder.setupOS2(sTypoAscender=UNITS, sTypoDescender=0, usWinAscent=UNITS, usWinDescent=0)
builder.setupPost()
(APP / 'assets/fonts').mkdir(parents=True, exist_ok=True)
builder.save(APP / 'assets/fonts/TNDiceIcons.ttf')

(APP / 'lib/common/app_icons.dart').write_text('\n'.join([
    "import 'package:flutter/widgets.dart';",
    '',
    '/// The icons of the app, made by tool/icons/build_icons.py. Show them with an AppIcon.',
    'class AppIcons {',
    "  static const String _fontFamily = 'TNDiceIcons';",
    '',
    *dart,
    '',
    '  /// The area behind the icons with two tones.',
    '  static final Map<IconData, IconData> tints = {',
    *tints,
    '  };',
    '}',
    '',
]))
print(len(ICONS), 'icons,', len(tints), 'with two tones')
