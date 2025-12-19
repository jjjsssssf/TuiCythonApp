import os
import sys
import time
import threading
import re
import textwrap
from cpython cimport bool
try:
    import msvcrt
except ImportError:
    msvcrt = None

cdef object ANSI_ESCAPE = re.compile(r'\x1B\[[0-?]*[ -/]*[@-~]')

cdef class Interface:
    def __init__(self):
        pass

    cpdef int visible_len(self, str s):
        if not s:
            return 0
        return len(ANSI_ESCAPE.sub('', s))

    cpdef void clear_abs(self):
        os.system("cls")

    cpdef void clear(self, int x, int y, int height, int width):
        cdef int x_start = x
        cdef int y_start = y
        cdef int clean_width = width + 2
        cdef int clean_height = height + 2
        cdef int i
        
        cdef list limpeza = []
        cdef str linha_em_branco = " " * clean_width

        for i in range(clean_height):
            limpeza.append(f"\033[{y_start + i};{x_start}H{linha_em_branco}")

        sys.stdout.write("".join(limpeza))
        sys.stdout.flush()

    cpdef void draw(self, int x, int y, int height, int width, str title="", str text_line="", str bg_color=""):
        cdef list frame = []
        cdef list linhas = text_line.split("\n") if text_line else []
        cdef str bg = bg_color if bg_color else ""
        cdef str reset_all = "\033[0m"
        cdef str cor_borda = "\033[37m"
        cdef str linha
        cdef int i, len_visivel, padding        
        frame.append(f"\033[{y};{x}H{bg}{cor_borda}╔{'═' * width}╗{reset_all}")
        for i in range(height):
            if i < len(linhas):
                linha = linhas[i]
            else:
                linha = ""

            len_visivel = self.visible_len(linha)
            if len_visivel > width:
                 linha = linha[:len(linha) - (len_visivel - width)]
                 len_visivel = width
            
            padding = width - len_visivel
            frame.append(
                f"\033[{y + i + 1};{x}H{bg}{cor_borda}║{bg}{linha}{' ' * padding}{bg}{cor_borda}║{reset_all}"
            )
        frame.append(f"\033[{y + height + 1};{x}H{bg}{cor_borda}╚{'═' * width}╝{reset_all}")
        sys.stdout.write("".join(frame))
        sys.stdout.flush()

    cpdef void dialogo_rpg(self, int x, int y, int width, int height, str texto, str title="", float speed=0.03):
        cdef list linhas_formatadas = textwrap.wrap(texto, width)
        cdef list paginas = []
        cdef int i, linha_idx, char_idx, pos_y, pos_x
        cdef bool pular_animacao
        cdef str linha, char
        cdef bytes key_byte
        
        for i in range(0, len(linhas_formatadas), height):
            paginas.append(linhas_formatadas[i:i + height])
            
        for pagina in paginas:
            self.draw(x, y, height, width, title=title, text_line="")
            pular_animacao = False
            
            for linha_idx, linha in enumerate(pagina):
                pos_y = y + 1 + linha_idx
                pos_x = x + 1
                sys.stdout.write(f"\033[{pos_y};{pos_x}H")
                
                if pular_animacao:
                    sys.stdout.write(linha)
                    continue
                
                for char_idx, char in enumerate(linha):
                    sys.stdout.write(char)
                    sys.stdout.flush()
                    time.sleep(speed)

                    if msvcrt and msvcrt.kbhit():
                        msvcrt.getch()
                        pular_animacao = True
                        sys.stdout.write(linha[char_idx + 1:])
                        break
            
            sys.stdout.write(f"\033[{y + height};{x + width}H\033[5m▼\033[0m")
            sys.stdout.flush()            
            while True:
                time.sleep(0.05)
                if msvcrt and msvcrt.kbhit():
                    key_byte = msvcrt.getch()
                    # Enter, Espaço ou Z
                    if key_byte in [b'\r', b' ', b'z']:
                        break

    cpdef void typewriter(self, int x, int y, str texto, float speed=0.03):
        cdef str buffer_texto = ""
        cdef bool pular = False
        cdef str char    
        for char in texto:
            buffer_texto += char
            self.text_(x, y, buffer_texto)
            sys.stdout.flush()            
            if not pular:
                if msvcrt and msvcrt.kbhit():
                    msvcrt.getch()
                    pular = True
                else:
                    time.sleep(speed)

    cpdef void text_(self, int x, int y, str texto):
        cdef list linhas = texto.split("\n")
        cdef list saida = []
        cdef int i
        for i, linha in enumerate(linhas):
            saida.append(f"\033[{y + i};{x}H{linha}")
        sys.stdout.write("".join(saida))

cdef class Inputs:
    def __init__(self):
        pass

    cdef int _visible_len(self, str s):
        return len(ANSI_ESCAPE.sub('', s))

    cpdef str prompt(self, int x, int y, int max_len=0):
        sys.stdout.write(f"\033[{y};{x}H")
        sys.stdout.flush()
        
        cdef list buffer = []
        cdef int start_x = x
        cdef bytes key
        cdef str typed
        cdef str char_str
        
        while True:
            if not msvcrt:
                return ""
            key = msvcrt.getch()
            if key == b'\r': # ENTER
                typed = "".join(buffer)
                sys.stdout.write(f"\033[{y};{start_x}H{' ' * len(buffer)}\033[{y};{start_x}H")
                sys.stdout.flush()
                return typed
            elif key == b'\x08':
                if buffer:
                    buffer.pop()
                    sys.stdout.write("\b \b")
                    sys.stdout.flush()
            
            else:
                try:
                    char_str = key.decode('utf-8', 'ignore')
                except:
                    continue
                
                if char_str.isprintable() and char_str != '':
                    if max_len == 0 or len(buffer) < max_len:
                        buffer.append(char_str)
                        sys.stdout.write(char_str)
                        sys.stdout.flush()

    cpdef str user_prompt(self, int x, int y, str text="", int max_len=0):
        sys.stdout.write(f"\033[{y};{x}H{text}")
        sys.stdout.flush()
        cdef int offset = self._visible_len(text)
        return self.prompt(x=x + offset, y=y, max_len=max_len)

    cpdef int menu_selector(self, int x, int y, list options, str title="MENU", str fg_selected="\033[37m", str bg_selected="\033[44m", str fg_normal="\033[90m"):
        if not msvcrt:
            print("Erro: Menu requer msvcrt (Windows)")
            return -1

        cdef int current_selection = 0
        cdef int n_options = len(options)
        cdef str BOLD = "\033[1m"
        cdef str RESET = "\033[0m"
        cdef int max_len = 0
        cdef str op
        
        for op in options:
            if len(op) > max_len:
                max_len = len(op)
        max_len += 2
        sys.stdout.write("\033[?25l")
        cdef int index, pos_y
        cdef str texto_base, texto_cheio, texto_final
        cdef bytes key, arrow
        try:
            while True:
                for index, option in enumerate(options):
                    pos_y = y + index
                    sys.stdout.write(f"\033[{pos_y};{x}H")
                    
                    if index == current_selection:
                        texto_base = f"> {option}"
                        texto_cheio = texto_base.ljust(max_len + 2)
                        sys.stdout.write(f"{bg_selected}{fg_selected}{BOLD}{texto_cheio}{RESET}")
                    else:
                        texto_base = f"  {option}"
                        texto_cheio = texto_base.ljust(max_len + 2)
                        sys.stdout.write(f"{fg_normal}{texto_cheio}{RESET}")
                
                sys.stdout.flush()
                key = msvcrt.getch()
                
                if key == b'\xe0': 
                    arrow = msvcrt.getch()
                    if arrow == b'H': # CIMA
                        current_selection -= 1
                        if current_selection < 0: current_selection = n_options - 1
                    elif arrow == b'P': # BAIXO
                        current_selection += 1
                        if current_selection >= n_options: current_selection = 0
                
                elif key == b'\r':
                    pos_y = y + current_selection
                    texto_final = f"> {options[current_selection]}".ljust(max_len + 2)
                    sys.stdout.write(f"\033[{pos_y};{x}H{RESET}\033[7;32m{texto_final}\033[0m")
                    time.sleep(0.15)
                    return current_selection
                
                elif key == b'\x1b':
                    return -1
        finally:
            sys.stdout.write("\033[?25h")

    cpdef object get_key(self):
        if not msvcrt:
            return None
        cdef bytes key
        cdef bytes special_key
        if msvcrt.kbhit():
            key = msvcrt.getch()            
            if key == b'\x00' or key == b'\xe0':
                special_key = msvcrt.getch()
                return b"special:" + special_key
            
            return key
            
        return None

cpdef tuple hex_to_rgb(str hex_color):
    hex_color = hex_color.lstrip('#')
    cdef int r = int(hex_color[0:2], 16)
    cdef int g = int(hex_color[2:4], 16)
    cdef int b = int(hex_color[4:6], 16)
    return (r, g, b)

cpdef int _scale(int x):
    if x < 48: return 0
    elif x < 115: return 1
    else: return (x - 35) // 40

cpdef int rgb_to_ansi256(int r, int g, int b):
    cdef int r_ = _scale(r)
    cdef int g_ = _scale(g)
    cdef int b_ = _scale(b)
    return 16 + (36 * r_) + (6 * g_) + b_

cdef class Animation:
    cdef public list frames
    cdef public int x
    cdef public int y
    cdef public double fps
    cdef public bool loop
    cdef public bool running
    cdef object thread

    def __init__(self, list frames, int x, int y, double fps=10.0, bool loop=True):
        self.frames = frames
        self.x = x
        self.y = y
        self.fps = fps
        self.loop = loop
        self.running = False
        self.thread = None

    cpdef void start(self):
        if not self.running:
            self.running = True
            self.thread = threading.Thread(target=self._run_wrapper, daemon=True)
            self.thread.start()

    cpdef void stop(self):
        self.running = False

    def _run_wrapper(self):
        self._run()

    cdef void _run(self):
        cdef double delay = 1.0 / self.fps
        cdef str frame
        while self.running:
            for frame in self.frames:
                if not self.running: break
                self._draw_frame(frame)
                time.sleep(delay)
            if not self.loop: break

    cdef void _draw_frame(self, str frame):
        sys.stdout.write("\033[s")
        cdef list linhas = frame.split("\n")
        cdef int i
        cdef str linha
        for i, linha in enumerate(linhas):
            sys.stdout.write(f"\033[{self.y + i};{self.x}H{linha}")
        sys.stdout.write("\033[u")
        sys.stdout.flush()

cdef class AnimationManager:
    cdef list animations
    def __init__(self):
        self.animations = []
    cpdef create(self, list frames, int x, int y, double fps=10.0, bool loop=True):
        cdef Animation anim = Animation(frames, x, y, fps, loop)
        self.animations.append(anim)
        return anim
    cpdef void stop_all(self):
        cdef Animation anim
        for anim in self.animations:
            anim.stop()

class Colors:
    RESET = "\033[0m"
    BOLD = "\033[1m"
    UNDERLINE = "\033[4m"
    REVERSE = "\033[7m"
    BLACK   = "\033[30m"
    RED     = "\033[31m"
    GREEN   = "\033[32m"
    YELLOW  = "\033[33m"
    BLUE    = "\033[34m"
    MAGENTA = "\033[35m"
    CYAN    = "\033[36m"
    WHITE   = "\033[37m"
    GRAYN         = "\033[90m"
    LIGHT_RED     = "\033[91m"
    LIGHT_GREEN   = "\033[92m"
    LIGHT_YELLOW  = "\033[93m"
    LIGHT_BLUE    = "\033[94m"
    LIGHT_MAGENTA = "\033[95m"
    LIGHT_CYAN    = "\033[96m"
    LIGHT_WHITE   = "\033[97m"
    BG_BLACK   = "\033[40m"
    BG_RED     = "\033[41m"
    BG_GREEN   = "\033[42m"
    BG_YELLOW  = "\033[43m"
    BG_BLUE    = "\033[44m"
    BG_MAGENTA = "\033[45m"
    BG_CYAN    = "\033[46m"
    BG_WHITE   = "\033[47m"
    BG_LIGHT_BLACK   = "\033[100m"
    BG_LIGHT_RED     = "\033[101m"
    BG_LIGHT_GREEN   = "\033[102m"
    BG_LIGHT_YELLOW  = "\033[103m"
    BG_LIGHT_BLUE    = "\033[104m"
    BG_LIGHT_MAGENTA = "\033[105m"
    BG_LIGHT_CYAN    = "\033[106m"
    BG_LIGHT_WHITE   = "\033[107m"

    @staticmethod
    def fg(color) -> str:
        cdef int r, g, b, ansi_code
        if isinstance(color, str) and color.startswith("#"):
            r, g, b = hex_to_rgb(color)
            ansi_code = rgb_to_ansi256(r, g, b)
            return f"\033[38;5;{ansi_code}m"
        return ""

    @staticmethod
    def bg(color) -> str:
        cdef int r, g, b, ansi_code
        if isinstance(color, str) and color.startswith("#"):
            r, g, b = hex_to_rgb(color)
            ansi_code = rgb_to_ansi256(r, g, b)
            return f"\033[48;5;{ansi_code}m"
        return ""