#!/bin/bash

docker run \
   	-v $HOME/.local/share/Chiaki-pd:/home/ps4/.local/share/Chiaki-pd \
   	-v $HOME/.config/Chiaki-pd:/home/ps4/.config/Chiaki-pd \
	-v /tmp/.X11-unix:/tmp/.X11-unix \
	--net host \
	-e DISPLAY=$DISPLAY \
	--device /dev/snd \
	--name chiaki \
	--rm \
	thestr4ng3r/chiaki

