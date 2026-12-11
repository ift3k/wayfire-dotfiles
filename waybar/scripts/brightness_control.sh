#!/bin/bash

# DDC/CI Feature Code 10 is Brightness

# 1. GET Brightness
if [ "$1" == "get" ]; then
    # Query monitor (can be slow, so we cache it technically, but this is direct)
    # We grep the number after "current value ="
    ddcutil getvcp 10 --terse | awk -F ' ' '{print $4}'

# 2. INCREASE Brightness
elif [ "$1" == "up" ]; then
    ddcutil setvcp 10 + 5

# 3. DECREASE Brightness
elif [ "$1" == "down" ]; then
    ddcutil setvcp 10 - 5
fi