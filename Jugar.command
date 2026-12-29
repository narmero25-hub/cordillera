#!/bin/zsh
# Cordillera en Godot. W/flechas maneja, S frena y reversa, espacio freno de mano, Shift turbo, C cámara (4),
# V centra la cámara, clic derecho y arrastrar mira alrededor, N otro carro, M manejo, X bajo, J caja manual (E/Q cambios), R rescate, H pito, T hora y clima, F fps, Esc menú. Sirve el mando.
# Antes de jugar, Godot importa lo nuevo (texturas, modelos, scripts) que llegó con git pull: la primera vez tarda un poco.
cd "$(dirname "$0")" || exit 1
GODOT=/Users/nico/Music/cordillera/.herramientas/godot/Godot.app/Contents/MacOS/Godot
echo "Preparando lo nuevo (la primera vez tarda uno o dos minutos)…"
"$GODOT" --headless --path . --import > /dev/null 2>&1
exec "$GODOT" --path .
