#!/bin/bash
# Desastre Gaming Store (version grafica). Copiar en ports. Requiere PortMaster y WiFi.
DIR="$(cd "$(dirname "$0")" && pwd)"
XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}
for c in /opt/system/Tools/PortMaster /opt/tools/PortMaster \
         "$XDG_DATA_HOME/PortMaster" "$DIR/PortMaster"; do
  [ -f "$c/control.txt" ] && controlfolder="$c" && break
done
exec > "$DIR/desastre_log.txt" 2>&1

# Actualizacion automatica del lanzador desde GitHub.
# Si no hay internet, continua con la version instalada.
SCRIPT_PATH="$DIR/DesastreGamingStore.sh"
UPDATE_URL="https://raw.githubusercontent.com/llabrapablo-prog/Desastre-Gaming-Store/main/DesastreGamingStore.sh"
UPDATE_TMP="$DIR/.DesastreGamingStore.sh.update"
if command -v curl >/dev/null 2>&1 && curl -fsSL --connect-timeout 5 --max-time 20 "$UPDATE_URL" -o "$UPDATE_TMP"; then
  if [ -s "$UPDATE_TMP" ] && ! cmp -s "$UPDATE_TMP" "$SCRIPT_PATH"; then
    chmod +x "$UPDATE_TMP"
    mv "$UPDATE_TMP" "$SCRIPT_PATH"
    echo "Lanzador actualizado desde GitHub. Reiniciando..."
    exec "$SCRIPT_PATH"
  fi
  rm -f "$UPDATE_TMP"
else
  rm -f "$UPDATE_TMP"
  echo "No se pudo comprobar actualizacion; se usa la version instalada."
fi
[ -z "$controlfolder" ] && echo "Falta PortMaster" && exit 1
source "$controlfolder/control.txt"
get_controls
export SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig"
export PYSDL2_DLL_PATH=/usr/lib
export PMDIR="$controlfolder"

python3 - "$(dirname "$DIR")" <<'PY'
import os, re, sys, glob, subprocess
pm, roms = os.environ["PMDIR"], sys.argv[1]
sys.path[:0] = [pm + "/exlibs", pm + "/pylibs"]
import sdl2, sdl2.sdlttf as ttf

URL = "https://raw.githubusercontent.com/llabrapablo-prog/Desastre-Gaming-Store/main/catalogo.txt"
CURL = ["curl", "-fsSL", "--proto", "=https", "--proto-redir", "=https", "--connect-timeout", "10"]

sdl2.SDL_Init(sdl2.SDL_INIT_VIDEO | sdl2.SDL_INIT_GAMECONTROLLER)
ttf.TTF_Init()
win = sdl2.SDL_CreateWindow(b"Desastre", 0, 0, 640, 480, sdl2.SDL_WINDOW_FULLSCREEN_DESKTOP)
ren = sdl2.SDL_CreateRenderer(win, -1, 0)
sdl2.SDL_RenderSetLogicalSize(ren, 640, 480)
fonts = sorted(glob.glob(pm + "/**/*.ttf", recursive=True) +
               glob.glob("/usr/share/fonts/**/*.ttf", recursive=True),
               key=lambda f: "NotoSans-Regular" not in f)
print("Fuente:", fonts[:1])
font = ttf.TTF_OpenFont(fonts[0].encode(), 24)
pads = [sdl2.SDL_GameControllerOpen(i) for i in range(sdl2.SDL_NumJoysticks())
        if sdl2.SDL_IsGameController(i)]

def text(t, x, y, color=(255, 255, 255)):
    s = ttf.TTF_RenderUTF8_Blended(font, t[:48].encode(), sdl2.SDL_Color(*color))
    tx = sdl2.SDL_CreateTextureFromSurface(ren, s)
    r = sdl2.SDL_Rect(x, y, s.contents.w, s.contents.h)
    sdl2.SDL_RenderCopy(ren, tx, None, r)
    sdl2.SDL_DestroyTexture(tx)
    sdl2.SDL_FreeSurface(s)

def box(x, y, w, h, color, filled=False):
    rect = sdl2.SDL_Rect(x, y, w, h)
    sdl2.SDL_SetRenderDrawColor(ren, *color, 255)
    if filled:
        sdl2.SDL_RenderFillRect(ren, rect)
    else:
        sdl2.SDL_RenderDrawRect(ren, rect)

def draw(message, games=(), sel=0):
    # Estetica retro neon inspirada en la pagina de Un Desastre Gaming
    navy = (10, 14, 35)
    cyan = (0, 220, 210)
    violet = (145, 75, 230)
    yellow = (255, 220, 40)
    pink = (255, 70, 155)
    white = (235, 240, 255)
    sdl2.SDL_SetRenderDrawColor(ren, *navy, 255)
    sdl2.SDL_RenderClear(ren)

    # Marco exterior y encabezado
    box(8, 8, 624, 464, cyan)
    box(13, 13, 614, 454, violet)
    box(22, 20, 596, 58, (20, 24, 55), True)
    box(22, 20, 596, 58, cyan)
    text("DESASTRE GAMING STORE", 38, 31, yellow)
    text("RETRO GAME CENTER  //  R36S", 40, 60, pink)

    # Panel principal
    box(22, 88, 596, 300, (18, 22, 49), True)
    box(22, 88, 596, 300, violet)
    text("CATALOGO DE JUEGOS", 38, 99, cyan)
    box(38, 130, 564, 2, pink, True)

    if not games:
        text("NO HAY JUEGOS PARA MOSTRAR", 48, 170, white)
        text("Revisa la conexion o el catalogo.", 48, 210, (170, 180, 210))
    else:
        first = max(0, min(sel - 5, len(games) - 9))
        for row, i in enumerate(range(first, min(len(games), first + 7))):
            g = games[i]
            y = 145 + row * 32
            if i == sel:
                box(34, y - 4, 572, 29, (38, 38, 85), True)
                box(34, y - 4, 572, 29, yellow)
                text(">", 46, y, pink)
                text(g[0], 70, y, yellow)
                text("[" + g[1].upper() + "]", 490, y, cyan)
            else:
                text(g[0], 70, y, white)
                text("[" + g[1].upper() + "]", 490, y, (125, 150, 190))

    # Barra inferior de controles y estado
    box(22, 400, 596, 54, (20, 24, 55), True)
    box(22, 400, 596, 54, cyan)
    text(message, 36, 410, yellow)
    text("ARRIBA/ABAJO: MOVER     A: ELEGIR     B: SALIR", 36, 433, white)
    sdl2.SDL_RenderPresent(ren)

def button():
    e, found = sdl2.SDL_Event(), None
    while sdl2.SDL_PollEvent(e):
        if e.type == sdl2.SDL_CONTROLLERBUTTONDOWN:
            found = e.cbutton.button
        elif e.type == sdl2.SDL_QUIT:
            found = sdl2.SDL_CONTROLLER_BUTTON_B
    sdl2.SDL_Delay(30)
    return found

def run(args, message, games, sel):
    # Si el DNS de la red falla (error 6), reintenta con el DNS de Cloudflare
    for extra in ([], ["--doh-url", "https://1.1.1.1/dns-query"]):
        p = subprocess.Popen(args[:1] + extra + args[1:])
        while p.poll() is None:
            button()
            draw(message, games, sel)
        print("curl termino con", p.returncode, "DNS alternativo" if extra else "DNS normal", flush=True)
        if p.returncode != 6:
            break
    return p.returncode == 0

def load():
    if not run(CURL + [URL, "-o", "/tmp/catalogo.txt"], "Cargando catalogo...", [], 0):
        return [], "Sin conexion. A: reintentar  B: salir"
    games = []
    for line in open("/tmp/catalogo.txt", encoding="utf-8-sig"):
        p = line.strip().split("|")
        if (len(p) == 5 and not p[0].startswith("#")
                and re.fullmatch(r"[a-z0-9]+", p[1])
                and re.fullmatch(r"[A-Za-z0-9_-][A-Za-z0-9._ -]*", p[2])
                and re.match(r"MIT|GPL|CC0|CC-BY|Freeware-autorizado|Permiso-autor", p[3])
                and re.match(r"https://", p[4])):
            games.append(p)
    return games, "A: descargar  B: salir" if games else "Catalogo vacio. B: salir"

games, message = load()
sel = 0
while True:
    draw(message, games, sel)
    b = button()
    if b == sdl2.SDL_CONTROLLER_BUTTON_B:
        break
    if b == sdl2.SDL_CONTROLLER_BUTTON_DPAD_UP and games:
        sel = (sel - 1) % len(games)
    if b == sdl2.SDL_CONTROLLER_BUTTON_DPAD_DOWN and games:
        sel = (sel + 1) % len(games)
    if b == sdl2.SDL_CONTROLLER_BUTTON_A:
        if not games:
            games, message = load()
            continue
        name, system, file, lic, url = games[sel]
        dest = os.path.join(roms, system)
        final, part = os.path.join(dest, file), os.path.join(dest, ".descarga.part")
        if not os.path.isdir(dest):
            message = "No existe la carpeta " + system
        elif os.path.exists(final):
            message = "Ya tenes este juego"
        elif run(CURL + [url, "-o", part], "Descargando...", games, sel):
            os.replace(part, final)
            message = "Listo. Reinicia EmulationStation"
        else:
            message = "Fallo la descarga. Revisa el WiFi"
sdl2.SDL_Quit()
PY
