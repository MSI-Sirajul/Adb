#!/bin/bash

# --- কালার কোড এবং UI ফাংশন ---
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m' # No Color

# স্ক্রিন পরিষ্কার করে এবং ব্যানার দেখায়
function show_banner() {
    clear
    echo -e "${CYAN}###########################################${NC}"
    echo -e "${CYAN}#                                         #${NC}"
    echo -e "${CYAN}#         ${YELLOW}::: ADB:TOOL v1.0 :::${CYAN}         #${NC}"
    echo -e "${CYAN}#         ${YELLOW}Developer: [Your Name]${CYAN}      #${NC}"
    echo -e "${CYAN}#                                         #${NC}"
    echo -e "${CYAN}###########################################${NC}"
    echo ""
}

# সফল বার্তা দেখায়
function success_message() {
    echo -e "${GREEN}[+] Success: $1${NC}"
}

# ব্যর্থ বার্তা দেখায়
function error_message() {
    echo -e "${RED}[-] Error: $1${NC}"
}

# সতর্কতা বার্তা দেখায়
function warning_message() {
    echo -e "${YELLOW}[!] Warning: $1${NC}"
}

# অপেক্ষা করার জন্য প্রম্পট
function press_enter() {
    echo ""
    read -p "Press Enter to continue..."
}

# --- প্যাকেজ এবং পরিবেশ সেটআপ ---
REQUIRED_PACKAGES=("android-tools" "coreutils" "ncurses-utils")
CONFIG_FILE="$HOME/.adb_tool_config" # IP এবং Port সংরক্ষণের জন্য
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )" # স্ক্রিপ্টের রানিং ডিরেক্টরি

# প্রয়োজনীয় প্যাকেজ চেক এবং ইনস্টল ফাংশন
function check_packages() {
    show_banner
    echo -e "${YELLOW}[*] Checking for required packages...${NC}"
    for pkg in "${REQUIRED_PACKAGES[@]}"; do
        if ! dpkg -s "$pkg" &>/dev/null; then
            echo -e "${YELLOW}[*] Installing: $pkg${NC}"
            pkg install -y "$pkg" > /dev/null 2>&1
            if [ $? -eq 0 ]; then
                success_message "$pkg installed."
            else
                error_message "Failed to install $pkg. Please install manually."
                exit 1
            fi
        fi
    done
    success_message "All required packages are installed."
    sleep 1

    # Termux storage সেটআপ চেক
    if [ ! -d "/sdcard" ]; then
        echo -e "${YELLOW}[*] Termux storage not set up. Running termux-setup-storage...${NC}"
        termux-setup-storage
        echo -e "${YELLOW}Please restart Termux and run the script again after granting storage permissions.${NC}"
        exit 0
    fi
}

# --- ডিভাইস সংযোগ ব্যবস্থাপনা ---
CONNECTED_DEVICE="" # বর্তমানে সংযুক্ত ডিভাইসের IP:Port
SAVED_IP=""
SAVED_PORT=""

# সংরক্ষিত কনফিগারেশন লোড করা
function load_config() {
    if [ -f "$CONFIG_FILE" ]; then
        source "$CONFIG_FILE"
        if [ -n "$SAVED_IP" ] && [ -n "$SAVED_PORT" ]; then
            #echo -e "${GREEN}[+] Saved device found: $SAVED_IP:$SAVED_PORT${NC}" # এই লাইনটি না দেখালে ভালো
            return 0
        fi
    fi
    return 1
}

# কনফিগারেশন সংরক্ষণ করা
function save_config() {
    echo "SAVED_IP=\"$1\"" > "$CONFIG_FILE"
    echo "SAVED_PORT=\"$2\"" >> "$CONFIG_FILE"
    success_message "Device configuration saved."
}

# ডিভাইসের সাথে সংযোগ স্থাপন
function connect_device() {
    show_banner
    echo -e "${YELLOW}[*] Checking for connected devices...${NC}"

    local existing_devices=$(adb devices | grep -E '\<device\>' | awk '{print $1}')
    if [ -n "$existing_devices" ]; then
        if [[ $(echo "$existing_devices" | wc -l) -eq 1 ]]; then
            CONNECTED_DEVICE="$existing_devices"
            success_message "Device $CONNECTED_DEVICE already connected!"
            sleep 1
            return 0
        else
            error_message "Multiple devices/emulators found. Please disconnect others or specify."
            echo -e "${YELLOW}Detected devices:${NC}"
            echo "$existing_devices" | while read -r line; do echo -e "${CYAN}- $line${NC}"; done
            error_message "Exiting to prevent ambiguity. Please manage connections manually."
            press_enter
            exit 1 # Multiple devices থাকলে Ambiguity এড়াতে exit
        fi
    fi

    # সংরক্ষিত ডিভাইস আছে কিনা চেক করা
    load_config
    if [ $? -eq 0 ]; then # যদি সংরক্ষিত ডিভাইস থাকে
        echo -e "${YELLOW}Saved device found: ${MAGENTA}$SAVED_IP:$SAVED_PORT${NC}"
        read -p "Connect to saved device? (y/n, default: y): " CONNECT_SAVED_CHOICE
        CONNECT_SAVED_CHOICE=${CONNECT_SAVED_CHOICE:-y} # Default to yes
        if [[ "$CONNECT_SAVED_CHOICE" == "y" || "$CONNECT_SAVED_CHOICE" == "Y" ]]; then
            echo -e "${YELLOW}[*] Attempting to connect to $SAVED_IP:$SAVED_PORT...${NC}"
            adb connect "$SAVED_IP:$SAVED_PORT" &>/dev/null
            if [ $? -eq 0 ]; then
                CONNECTED_DEVICE="$SAVED_IP:$SAVED_PORT"
                success_message "Connected to $CONNECTED_DEVICE!"
                sleep 1
                return 0
            else
                error_message "Failed to connect to saved device. It might be offline or port changed."
                read -p "Do you want to clear saved config? (y/n, default: y): " CLEAR_CONFIG_CHOICE
                CLEAR_CONFIG_CHOICE=${CLEAR_CONFIG_CHOICE:-y} # Default to yes
                if [[ "$CLEAR_CONFIG_CHOICE" == "y" || "$CLEAR_CONFIG_CHOICE" == "Y" ]]; then
                    rm -f "$CONFIG_FILE"
                    success_message "Saved config cleared."
                    SAVED_IP=""
                    SAVED_PORT=""
                fi
            fi
        fi
    fi

    # নতুন সংযোগের জন্য IP/Port ইনপুট
    echo -e "${YELLOW}[*] No active connection found. Let's set up a new one.${NC}"
    read -p "${YELLOW}Enter target device IP address: ${NC}" IP_ADDR
    read -p "${YELLOW}Enter target device Port (e.g., 5555): ${NC}" PORT

    if [[ -z "$IP_ADDR" || -z "$PORT" ]]; then
        error_message "IP address or Port cannot be empty. Returning to main menu."
        sleep 2
        return 1
    fi

    echo -e "${YELLOW}Do you need to pair the device (for new wireless connection)? (y/n, default: n):${NC}"
    read -p "Pair? (y/n): " PAIR_CHOICE
    PAIR_CHOICE=${PAIR_CHOICE:-n} # Default to no
    if [[ "$PAIR_CHOICE" == "y" || "$PAIR_CHOICE" == "Y" ]]; then
        read -p "${YELLOW}Enter pairing code: ${NC}" PAIR_CODE
        echo -e "${YELLOW}[*] Attempting to pair $IP_ADDR:$PORT with code $PAIR_CODE...${NC}"
        adb pair "$IP_ADDR:$PORT" "$PAIR_CODE"
        if [ $? -eq 0 ]; then
            success_message "Device paired successfully! Now connecting..."
        else
            error_message "Failed to pair device. Please check pairing code and try again."
            press_enter
            return 1
        fi
    fi

    echo -e "${YELLOW}[*] Attempting to connect to $IP_ADDR:$PORT...${NC}"
    adb connect "$IP_ADDR:$PORT" &>/dev/null
    if [ $? -eq 0 ]; then
        CONNECTED_DEVICE="$IP_ADDR:$PORT"
        success_message "Connected to $CONNECTED_DEVICE!"
        save_config "$IP_ADDR" "$PORT"
        sleep 1
        return 0
    else
        error_message "Failed to connect to $IP_ADDR:$PORT. Please check IP, Port, and ensure wireless debugging is on."
        CONNECTED_DEVICE=""
        press_enter
        return 1
    fi
}

# --- প্রধান মেনু ফাংশন ---
function main_menu() {
    while true; do
        show_banner
        if [ -n "$CONNECTED_DEVICE" ]; then
            echo -e "${BLUE}Connected Device: ${GREEN}$CONNECTED_DEVICE${NC}"
        else
            echo -e "${RED}No Device Connected. Attempting to reconnect...${NC}"
            if ! connect_device; then
                # সংযোগ ব্যর্থ হলে, ডিসকানেক্টেড অবস্থায় মেনু দেখাবে, ইউজার আবার সংযোগ করতে পারে।
                warning_message "Connection failed. Please connect a device to use full features."
            fi
        fi
        echo ""
        echo -e "${YELLOW}Please select an option:${NC}"
        echo -e "${GREEN}1: System Info (Device Information)${NC}"
        echo -e "${GREEN}2: App List (Installed Applications)${NC}"
        echo -e "${GREEN}3: Open App (Launch an Application)${NC}"
        echo -e "${GREEN}4: Install App (Install an APK file)${NC}"
        echo -e "${GREEN}5: Uninstall App (Remove an Application)${NC}"
        echo -e "${GREEN}6: Cam Pic (Take a Photo via Screencap)${NC}"
        echo -e "${GREEN}7: Browse & Download Files (Device File System)${NC}" # আপডেট করা নাম
        echo -e "${GREEN}8: Send File (Upload File to Device)${NC}"
        echo -e "${GREEN}9: Disconnect Device${NC}"
        echo -e "${GREEN}0: Exit ADB:TOOL${NC}"
        echo ""
        read -p "Your Choice: " CHOICE

        if [ -z "$CONNECTED_DEVICE" ] && [[ "$CHOICE" -ne "0" && "$CHOICE" -ne "9" ]]; then
            error_message "Please connect a device first (or choose option 9 to disconnect/0 to exit)."
            press_enter
            continue
        fi

        case $CHOICE in
            1) system_info ;;
            2) app_list ;;
            3) open_app ;;
            4) install_app ;;
            5) uninstall_app ;;
            6) cam_pic ;;
            7) browse_device_files ;; # আপডেট করা ফাংশন
            8) send_file ;;
            9) disconnect_device ;;
            0) echo -e "${BLUE}Exiting ADB:TOOL. Goodbye!${NC}"; exit 0 ;;
            *) error_message "Invalid option, please try again."; sleep 1 ;;
        esac
    done
}

# --- ইন্টারেক্টিভ তালিকা দেখানোর জন্য হেল্পার ফাংশন ---
function display_list_in_box() {
    local title="$1"
    shift
    local items=("$@")
    local max_len=0
    for item in "${items[@]}"; do
        if (( ${#item} > max_len )); then
            max_len=${#item}
        fi
    done
    local box_width=$(( max_len + 7 )) # Number + space + item + padding

    echo ""
    echo -e "${MAGENTA}+$(printf '%.0s-' $(seq 1 "$box_width"))+${NC}"
    echo -e "${MAGENTA}| ${YELLOW}$title$(printf '%.0s ' $(seq 1 $(( box_width - ${#title} - 3 )))) |${NC}"
    echo -e "${MAGENTA}+$(printf '%.0s-' $(seq 1 "$box_width"))+${NC}"
    for i in "${!items[@]}"; do
        local num=$((i+1))
        local item="${items[$i]}"
        printf "${MAGENTA}| ${GREEN}%-3s${NC} %-${max_len}s ${MAGENTA}|${NC}\n" "$num:" "$item"
    done
    echo -e "${MAGENTA}+$(printf '%.0s-' $(seq 1 "$box_width"))+${NC}"
    echo ""
}


# --- অপশন 1: সিস্টেম তথ্য ---
function system_info() {
    show_banner
    echo -e "${YELLOW}[*] Fetching system information for ${GREEN}$CONNECTED_DEVICE${NC}"
    echo -e "${BLUE}-----------------------------------${NC}"
    if adb -s "$CONNECTED_DEVICE" shell getprop | more; then
        success_message "System info fetched successfully."
    else
        error_message "Failed to fetch system info."
    fi
    echo -e "${BLUE}-----------------------------------${NC}"
    press_enter
}

# --- অপশন 2: অ্যাপ তালিকা ---
function app_list() {
    show_banner
    echo -e "${YELLOW}[*] Fetching all installed app list from ${GREEN}$CONNECTED_DEVICE${NC}"
    local ALL_PACKAGES_RAW=$(adb -s "$CONNECTED_DEVICE" shell pm list packages | sed 's/package://g' | sort)
    
    if [ -z "$ALL_PACKAGES_RAW" ]; then
        error_message "No apps found or failed to retrieve app list."
        press_enter
        return
    fi
    
    # অ্যাপের প্যাকেজ নাম থেকে শুধুমাত্র নাম আলাদা করার চেষ্টা
    local ALL_PACKAGES=()
    while IFS= read -r line; do
        ALL_PACKAGES+=("$line")
    done <<< "$ALL_PACKAGES_RAW"

    display_list_in_box "Installed Applications" "${ALL_PACKAGES[@]}"
    success_message "App list fetched successfully."
    press_enter
}

# --- অপশন 3: অ্যাপ চালু করা ---
function open_app() {
    show_banner
    echo -e "${YELLOW}[*] Fetching third-party app list from ${GREEN}$CONNECTED_DEVICE${NC} to open...${NC}"
    local PACKAGE_LIST_RAW=$(adb -s "$CONNECTED_DEVICE" shell pm list packages -3 | sed 's/package://g' | sort)

    if [ -z "$PACKAGE_LIST_RAW" ]; then
        error_message "No third-party apps found or failed to retrieve app list."
        press_enter
        return
    fi

    local PACKAGE_ARRAY=()
    while IFS= read -r line; do
        PACKAGE_ARRAY+=("$line")
    done <<< "$PACKAGE_LIST_RAW"
    
    display_list_in_box "Select App to Open" "${PACKAGE_ARRAY[@]}"
    echo ""
    read -p "${YELLOW}Enter the number of the app to open: ${NC}" APP_NUM

    local SELECTED_PACKAGE="${PACKAGE_ARRAY[$((APP_NUM-1))]}"
    if [ -z "$SELECTED_PACKAGE" ]; then
        error_message "Invalid app number or no app selected."
        sleep 1
        return
    fi

    echo -e "${YELLOW}[*] Attempting to open ${GREEN}${SELECTED_PACKAGE}${YELLOW} on ${GREEN}$CONNECTED_DEVICE${NC}..."
    if adb -s "$CONNECTED_DEVICE" shell monkey -p "$SELECTED_PACKAGE" -c android.intent.category.LAUNCHER 1; then
        success_message "${SELECTED_PACKAGE} opened successfully."
    else
        error_message "Failed to open ${SELECTED_PACKAGE}. Ensure it's a launchable app."
    fi
    press_enter
}

# --- অপশন 4: অ্যাপ ইন্সটল করা ---
function install_app() {
    show_banner
    echo -e "${YELLOW}Enter the full path of the APK file to install.${NC}"
    echo -e "${YELLOW}Default directory for selection: ${MAGENTA}$SCRIPT_DIR${NC}"
    echo -e "${YELLOW}You can drag & drop the file into Termux or type the path.${NC}"
    read -p "APK File Path (Default: $SCRIPT_DIR/): " APK_PATH

    # যদি ইউজার কিছু না লেখে, তবে ডিফল্ট ডিরেক্টরি ব্যবহার করবে না।
    # বরং ইউজারকে একটি সম্পূর্ণ পাথ দিতে হবে, ডিফল্ট ডিরেক্টরির ধারণাটি শুধুমাত্র একটি ইঙ্গিত।
    # যদি শুধু ফাইলের নাম দেয়, তাহলে স্ক্রিপ্ট ডিরেক্টরির সাথে যুক্ত করার চেষ্টা করবে।
    if [[ "$APK_PATH" == /* ]]; then # Absolute path
        : # Do nothing, it's already an absolute path
    elif [[ -z "$APK_PATH" ]]; then # Empty input
        error_message "No APK file path provided. Aborting installation."
        press_enter
        return
    else # Relative path, assume relative to script directory
        APK_PATH="$SCRIPT_DIR/$APK_PATH"
    fi

    if [ ! -f "$APK_PATH" ]; then
        error_message "APK file not found at ${RED}${APK_PATH}${NC}. Please check the path."
        press_enter
        return
    fi

    echo -e "${YELLOW}[*] Installing ${GREEN}$APK_PATH${YELLOW} on ${GREEN}$CONNECTED_DEVICE${NC}..."
    if adb -s "$CONNECTED_DEVICE" install "$APK_PATH"; then
        success_message "App installed successfully."
    else
        error_message "Failed to install app. Check if the app is already installed, for compatibility, or other errors."
    fi
    press_enter
}

# --- অপশন 5: অ্যাপ আনইনস্টল করা ---
function uninstall_app() {
    show_banner
    echo -e "${YELLOW}[*] Fetching third-party app list from ${GREEN}$CONNECTED_DEVICE${NC} to uninstall...${NC}"
    local PACKAGE_LIST_RAW=$(adb -s "$CONNECTED_DEVICE" shell pm list packages -3 | sed 's/package://g' | sort)

    if [ -z "$PACKAGE_LIST_RAW" ]; then
        error_message "No third-party apps found or failed to retrieve app list."
        press_enter
        return
    fi

    local PACKAGE_ARRAY=()
    while IFS= read -r line; do
        PACKAGE_ARRAY+=("$line")
    done <<< "$PACKAGE_LIST_RAW"

    display_list_in_box "Select App to Uninstall" "${PACKAGE_ARRAY[@]}"
    echo ""
    read -p "${YELLOW}Enter the number of the app to uninstall: ${NC}" APP_NUM

    local SELECTED_PACKAGE="${PACKAGE_ARRAY[$((APP_NUM-1))]}"
    if [ -z "$SELECTED_PACKAGE" ]; then
        error_message "Invalid app number or no app selected."
        sleep 1
        return
    fi

    echo -e "${YELLOW}[*] Uninstalling ${GREEN}${SELECTED_PACKAGE}${YELLOW} from ${GREEN}$CONNECTED_DEVICE${NC}..."
    if adb -s "$CONNECTED_DEVICE" uninstall "$SELECTED_PACKAGE"; then
        success_message "${SELECTED_PACKAGE} uninstalled successfully."
    else
        error_message "Failed to uninstall ${SELECTED_PACKAGE}. Check if it's a system app or for other errors."
    fi
    press_enter
}

# --- অপশন 6: ক্যামেরা থেকে ছবি তোলা (স্ক্রিনশট) ---
function cam_pic() {
    show_banner
    echo -e "${YELLOW}Select Camera (Note: This function takes a screenshot of the active camera app, cannot directly control front/back camera):${NC}"
    echo -e "${GREEN}1: Take a general screenshot${NC}"
    # যদি আপনি ক্যামেরা অ্যাপ খোলার চেষ্টা করতে চান, তাহলে নিচের লাইনগুলো আনকমেন্ট করতে পারেন
    # echo -e "${GREEN}1: Back Camera (Will try to open default camera app and take screenshot)${NC}"
    # echo -e "${GREEN}2: Front Camera (Will try to open default camera app and take screenshot)${NC}"
    read -p "Choice (default: 1): " CAM_CHOICE
    CAM_CHOICE=${CAM_CHOICE:-1}

    local PHOTO_NAME="adb_tool_pic_$(date +%Y%m%d_%H%M%S).png"
    local DEVICE_PATH="/sdcard/DCIM/Camera/$PHOTO_NAME"
    local LOCAL_PATH="$SCRIPT_DIR/$PHOTO_NAME" # Termux এর স্ক্রিপ্ট ডিরেক্টরি

    case $CAM_CHOICE in
        1)
            # যদি ক্যামেরা অ্যাপ খোলার চেষ্টা করতে চান, তাহলে নিচের লাইনটি ব্যবহার করুন
            # adb -s "$CONNECTED_DEVICE" shell am start -a android.media.action.STILL_IMAGE_CAMERA &>/dev/null
            # sleep 2 # ক্যামেরা অ্যাপ খুলতে সময় দিন
            echo -e "${YELLOW}[*] Taking screenshot from ${GREEN}$CONNECTED_DEVICE${NC}..."
            if adb -s "$CONNECTED_DEVICE" shell screencap -p "$DEVICE_PATH"; then
                success_message "Screenshot taken on device. Downloading..."
                if adb -s "$CONNECTED_DEVICE" pull "$DEVICE_PATH" "$LOCAL_PATH"; then
                    success_message "Photo downloaded to ${GREEN}$LOCAL_PATH${NC} successfully."
                    # ছবি তোলার পর ডিভাইস থেকে মুছে ফেলা
                    adb -s "$CONNECTED_DEVICE" shell rm "$DEVICE_PATH" &>/dev/null
                    success_message "Temporary photo removed from device."
                else
                    error_message "Failed to download photo. Check device path and permissions."
                fi
            else
                error_message "Failed to take screenshot. Ensure device screen is on."
            fi
            ;;
        # যদি 2য় অপশন চান, তবে এখানে যোগ করুন
        # 2) ...
        *)
            error_message "Invalid choice. Taking a general screenshot."
            sleep 1
            cam_pic # আবার ফাংশনটি কল করা যাতে সঠিক ইনপুট নেওয়া যায়
            return
            ;;
    esac
    press_enter
}

# --- অপশন 7: ডিভাইসের ফাইল সিস্টেম ব্রাউজ করা এবং ফাইল ডাউনলোড ---
function browse_device_files() {
    local current_device_path="/sdcard" # ডিভাইসের বর্তমান ডিরেক্টরি
    
    while true; do
        show_banner
        echo -e "${YELLOW}[*] Browsing files on ${GREEN}$CONNECTED_DEVICE${NC}"
        echo -e "${YELLOW}Current Device Path: ${CYAN}$current_device_path${NC}"
        echo -e "${BLUE}-----------------------------------${NC}"

        local file_list_raw=$(adb -s "$CONNECTED_DEVICE" shell "ls -p '$current_device_path'")
        
        if [ $? -ne 0 ]; then
            error_message "Failed to list directory contents for ${CYAN}$current_device_path${NC}. Check path/permissions."
            current_device_path="/" # ত্রুটি হলে রুট ডিরেক্টরিতে ফেরত
            press_enter
            continue
        fi

        local directories=()
        local files=()
        
        # ফাইল ও ডিরেক্টরি আলাদা করা
        while IFS= read -r line; do
            if [[ "$line" == *"/" ]]; then # ডিরেক্টরি
                directories+=("${line%/}") # / সরায়
            else # ফাইল
                files+=("$line")
            fi
        done <<< "$file_list_raw"
        
        local items_to_display=()
        local count=1
        
        # .. ডিরেক্টরি যোগ করা
        if [[ "$current_device_path" != "/" ]]; then
            items_to_display+=(".. (Go Up)")
        fi

        # ডিরেক্টরিগুলি যোগ করা
        for dir in "${directories[@]}"; do
            items_to_display+=("${dir} (Directory)")
        done
        
        # ফাইলগুলি যোগ করা
        for file in "${files[@]}"; do
            items_to_display+=("${file} (File)")
        done

        if [ ${#items_to_display[@]} -eq 0 ]; then
             warning_message "No items found in this directory."
        fi

        display_list_in_box "Directory Contents" "${items_to_display[@]}"
        echo -e "${BLUE}-----------------------------------${NC}"
        
        echo -e "${YELLOW}Enter number to select item, 'd' to download current directory, 'q' to quit browsing:${NC}"
        read -p "Choice: " BROWSE_CHOICE

        if [[ "$BROWSE_CHOICE" == "q" || "$BROWSE_CHOICE" == "Q" ]]; then
            success_message "Exiting file browser."
            break
        elif [[ "$BROWSE_CHOICE" == "d" || "$BROWSE_CHOICE" == "D" ]]; then
            echo -e "${YELLOW}Downloading all files from ${CYAN}$current_device_path${NC} to ${MAGENTA}$SCRIPT_DIR/$current_device_path_basename${NC} (excluding subdirectories)...${NC}"
            
            # টার্মাক্স ফোল্ডারের নাম তৈরি
            local current_device_path_basename=$(basename "$current_device_path")
            local local_download_dir="$SCRIPT_DIR/$current_device_path_basename"
            
            mkdir -p "$local_download_dir" # নিশ্চিত করুন যে ফোল্ডারটি আছে
            
            local downloaded_count=0
            local failed_count=0

            for file_item in "${files[@]}"; do
                local remote_file_path="$current_device_path/$file_item"
                local local_file_path="$local_download_dir/$file_item"
                echo -e "${YELLOW}[*] Pulling $remote_file_path...${NC}"
                if adb -s "$CONNECTED_DEVICE" pull "$remote_file_path" "$local_file_path"; then
                    success_message "Downloaded: $file_item"
                    ((downloaded_count++))
                else
                    error_message "Failed to download: $file_item"
                    ((failed_count++))
                fi
            done
            success_message "Download process finished. Downloaded $downloaded_count files, failed $failed_count."
            press_enter

        elif [[ "$BROWSE_CHOICE" =~ ^[0-9]+$ ]] && (( BROWSE_CHOICE > 0 && BROWSE_CHOICE <= ${#items_to_display[@]} )); then
            local selected_item_info="${items_to_display[$((BROWSE_CHOICE-1))]}"
            local selected_item_name=$(echo "$selected_item_info" | sed 's/ (.*)//') # "(Directory)" বা "(File)" অংশ সরায়
            
            if [[ "$selected_item_info" == *"(Go Up)"* ]]; then
                current_device_path=$(dirname "$current_device_path")
                if [ "$current_device_path" == "//" ]; then current_device_path="/"; fi # রুট ডিরেক্টরি হ্যান্ডলিং
            elif [[ "$selected_item_info" == *"(Directory)"* ]]; then
                current_device_path="$current_device_path/$selected_item_name"
                current_device_path=$(echo "$current_device_path" | sed 's/\/\//\//g') # ডাবল স্ল্যাশ ঠিক করা
            elif [[ "$selected_item_info" == *"(File)"* ]]; then
                echo -e "${YELLOW}Selected file: ${GREEN}$selected_item_name${NC}"
                read -p "${YELLOW}Download this file to Termux? (y/n, default: y): ${NC}" DOWNLOAD_FILE_CHOICE
                DOWNLOAD_FILE_CHOICE=${DOWNLOAD_FILE_CHOICE:-y}
                if [[ "$DOWNLOAD_FILE_CHOICE" == "y" || "$DOWNLOAD_FILE_CHOICE" == "Y" ]]; then
                    local remote_file_path="$current_device_path/$selected_item_name"
                    local local_download_path="$SCRIPT_DIR/$selected_item_name"
                    echo -e "${YELLOW}[*] Pulling ${remote_file_path} to ${MAGENTA}$local_download_path${NC}..."
                    if adb -s "$CONNECTED_DEVICE" pull "$remote_file_path" "$local_download_path"; then
                        success_message "File downloaded successfully to ${GREEN}$local_download_path${NC}."
                    else
                        error_message "Failed to download file."
                    fi
                else
                    warning_message "File download skipped."
                fi
                press_enter
            fi
        else
            error_message "Invalid choice. Please enter a number or 'q'/'d'."
            press_enter
        fi
    done
    press_enter
}


# --- অপশন 8: ফাইল পাঠানো ---
function send_file() {
    show_banner
    echo -e "${YELLOW}Enter the full path of the file you want to send from Termux.${NC}"
    echo -e "${YELLOW}Default directory for selection: ${MAGENTA}$SCRIPT_DIR${NC}"
    read -p "Local File Path (Default: $SCRIPT_DIR/): " LOCAL_FILE_TO_SEND

    if [[ "$LOCAL_FILE_TO_SEND" == /* ]]; then # Absolute path
        :
    elif [[ -z "$LOCAL_FILE_TO_SEND" ]]; then # Empty input
        error_message "No local file path provided. Aborting transfer."
        press_enter
        return
    else # Relative path, assume relative to script directory
        LOCAL_FILE_TO_SEND="$SCRIPT_DIR/$LOCAL_FILE_TO_SEND"
    fi

    if [ ! -f "$LOCAL_FILE_TO_SEND" ]; then
        error_message "Local file not found at ${RED}$LOCAL_FILE_TO_SEND${NC}. Please check the path."
        press_enter
        return
    fi

    echo -e "${YELLOW}Enter the destination path on the connected device (e.g., /sdcard/Download/).${NC}"
    read -p "Device Destination Path: " DEVICE_DEST_PATH

    if [ -z "$DEVICE_DEST_PATH" ]; then
        error_message "Destination path on device cannot be empty. Aborting file transfer."
        press_enter
        return
    fi

    echo -e "${YELLOW}[*] Sending ${GREEN}$LOCAL_FILE_TO_SEND${YELLOW} to ${CYAN}$DEVICE_DEST_PATH${YELLOW} on ${GREEN}$CONNECTED_DEVICE${NC}..."
    if adb -s "$CONNECTED_DEVICE" push "$LOCAL_FILE_TO_SEND" "$DEVICE_DEST_PATH"; then
        success_message "File sent successfully."
    else
        error_message "Failed to send file. Check destination path and device permissions."
    fi
    press_enter
}

# --- অপশন 9: ডিভাইস ডিসকানেক্ট করা ---
function disconnect_device() {
    show_banner
    if [ -n "$CONNECTED_DEVICE" ]; then
        echo -e "${YELLOW}[*] Disconnecting from $CONNECTED_DEVICE...${NC}"
        adb disconnect "$CONNECTED_DEVICE" &>/dev/null
        if [ $? -eq 0 ]; then
            success_message "Disconnected from $CONNECTED_DEVICE."
            CONNECTED_DEVICE=""
            # rm -f "$CONFIG_FILE" # যদি চান যে ডিসকানেক্ট করলে সেভড কনফিগারেশনও মুছে যাবে
        else
            error_message "Failed to disconnect from $CONNECTED_DEVICE."
        fi
    else
        error_message "No device is currently connected."
    fi
    press_enter
}


# --- স্ক্রিপ্ট শুরু ---
check_packages
connect_device # স্ক্রিপ্ট শুরুর সময়ই সংযোগের চেষ্টা করবে
main_menu