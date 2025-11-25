#!/usr/bin/env python3

import os
import subprocess
import sys
import time
import json # To save/load multiple device IPs

# -------------------------------------------------------------------
# AUTO INSTALL REQUIRED PYTHON MODULES
# -------------------------------------------------------------------
required = ["rich"]
for pkg in required:
    try:
        __import__(pkg)
    except ImportError:
        print("Installing...")
        subprocess.call([sys.executable, "-m", "pip", "install", pkg],
                        stdout=subprocess.DEVNULL,
                        stderr=subprocess.DEVNULL)

from rich import print
from rich.panel import Panel
from rich.console import Console
from rich.table import Table
from rich.prompt import Prompt
from rich.prompt import IntPrompt
from rich.spinner import Spinner

console = Console()

# ---------- UTILITY ---------- #

def run_cmd(cmd, check_error=True, capture_stderr=True):
    try:
        if capture_stderr:
            result = subprocess.check_output(cmd, shell=True, stderr=subprocess.PIPE)
            output = result.stdout.decode().strip()
            error = result.stderr.decode().strip()
        else:
            result = subprocess.check_output(cmd, shell=True, stderr=subprocess.STDOUT)
            output = result.decode().strip()
            error = None # No separate stderr if merged

        if check_error and error:
            return None, error # Return output and no error
        return output, None
    except subprocess.CalledProcessError as e:
        return None, e.stderr.decode().strip() if capture_stderr else e.output.decode().strip()
    except Exception as e:
        return None, str(e)

def clear():
    os.system("clear")

# -------------------------------------------------------------------
# AUTO CHECK + INSTALL ADB IF MISSING
# -------------------------------------------------------------------

def check_required_packages():
    console.print("[yellow]Checking required packages...[/yellow]")

    adb_exists, error = run_cmd("which adb")
    if not adb_exists:
        console.print("[cyan]Installing ADB tools...[/cyan]")
        spinner = Spinner("dots", text="Installing android-tools...")
        with console.status(spinner) as status:
            install_output, install_error = run_cmd("pkg install -y android-tools", capture_stderr=False)
            if install_error:
                console.print(f"[red]Failed to install required packages: {install_error}[/red]")
                sys.exit()
            else:
                console.print("[green]ADB Installed[/green]")
                # Verify ADB installation again
                adb_exists_after_install, _ = run_cmd("which adb")
                if not adb_exists_after_install:
                    console.print("[red]ADB was installed, but 'adb' command not found in PATH. Please restart Termux or check your PATH.[/red]")
                    sys.exit()


# -------------------------------------------------------------------
# DEVICE CONNECTION + AUTO RECONNECT LOGIC (for multiple devices)
# -------------------------------------------------------------------

saved_devices_path = "/data/data/com.termux/files/home/.pyadb_saved_devices.json"

def save_devices(devices):
    with open(saved_devices_path, "w") as f:
        json.dump(devices, f)

def load_devices():
    if os.path.exists(saved_devices_path):
        with open(saved_devices_path, "r") as f:
            try:
                return json.load(f)
            except json.JSONDecodeError:
                return {} # Return empty if file is corrupt
    return {}

def get_connected_devices():
    output, error = run_cmd("adb devices")
    if error:
        console.print(f"[red]Error checking devices: {error}[/red]")
        return []

    devices = []
    lines = output.split("\n")
    for ln in lines:
        if "device" in ln and not ln.startswith("List"):
            parts = ln.split()
            if len(parts) >= 2:
                devices.append(parts[0])
    return devices

def device_connected(device_serial=None):
    connected_devices = get_connected_devices()
    if device_serial:
        return device_serial in connected_devices
    return len(connected_devices) > 0

def select_device_from_list():
    connected_devices = get_connected_devices()
    if not connected_devices:
        return None, "[red]No devices currently connected.[/red]"

    table = Table(title="Currently Connected Devices", border_style="cyan")
    table.add_column("No", style="cyan")
    table.add_column("Device ID", style="green")

    for i, dev_id in enumerate(connected_devices):
        table.add_row(str(i+1), dev_id)

    console.print(table)

    while True:
        try:
            choice = IntPrompt.ask("Select a device by number or '0' to cancel", choices=[str(i) for i in range(len(connected_devices) + 1)])
            if choice == 0:
                return None, "[yellow]Device selection cancelled.[/yellow]"
            if 1 <= choice <= len(connected_devices):
                return connected_devices[choice-1], None
            else:
                console.print("[red]Invalid choice. Please enter a valid number.[/red]")
        except ValueError:
            console.print("[red]Invalid input. Please enter a number.[/red]")
        except Exception as e:
            console.print(f"[red]An unexpected error occurred: {e}[/red]")
            return None, "[red]Device selection failed due to an error.[/red]"


def connect_new_device_flow():
    console.print("[red]No device detected or new connection requested! Pairing/Connecting required.[/red]")
    
    pair_code = Prompt.ask("Enter Pair Code")
    pairing_ip_port = Prompt.ask("Enter IP:Port (pairing port)")

    spinner = Spinner("dots", text=f"Pairing with {pairing_ip_port}...")
    with console.status(spinner) as status:
        pair_result, pair_error = run_cmd(f"adb pair {pairing_ip_port} {pair_code}")

    if pair_error or "success" not in (pair_result or "").lower():
        console.print(f"[red]Pairing Failed: {pair_error or 'Unknown error'}[/red]")
        return False

    console.print("[green]Paired Successfully[/green]")

    ip = pairing_ip_port.split(":")[0]
    connect_port = Prompt.ask("Enter Connect Port (example: 5555)")
    final_addr = f"{ip}:{connect_port}"

    spinner = Spinner("dots", text=f"Connecting to {final_addr}...")
    with console.status(spinner) as status:
        connect_result, connect_error = run_cmd(f"adb connect {final_addr}")

    if connect_error or "connected" not in (connect_result or ""):
        console.print(f"[red]Connection Failed: {connect_error or 'Unknown error'}[/red]")
        return False

    console.print("[green]Connected Successfully[/green]")
    
    # Save the new device IP
    devices = load_devices()
    devices[final_addr] = final_addr # Store by IP for simplicity, can add device name later
    save_devices(devices)
    console.print(f"[green]Device {final_addr} saved for future reconnect.[/green]")
    return True

def ensure_device_connected_and_selected():
    global current_device_serial
    
    connected_devices = get_connected_devices()
    if connected_devices:
        if current_device_serial and current_device_serial in connected_devices:
            # Current device is still connected, no need to re-select
            return True
        else:
            # Current device disconnected or not set, ask to select from connected
            console.print("[yellow]Multiple devices found or current device disconnected. Please select a device.[/yellow]")
            selected, error = select_device_from_list()
            if selected:
                current_device_serial = selected
                console.print(f"[green]Device '{current_device_serial}' selected.[/green]")
                return True
            else:
                console.print(error)
                console.print("[yellow]Do you want to connect a new device?[/yellow]")
                if Prompt.ask("Connect new device?", choices=["y", "n"]).lower() == "y":
                    return connect_new_device_flow()
                return False

    # No devices currently connected, try auto reconnect from saved
    saved_devices = load_devices()
    if saved_devices:
        console.print("[yellow]No devices found. Trying to reconnect to saved devices...[/yellow]")
        reconnected = False
        for ip_port in saved_devices.keys():
            spinner = Spinner("dots", text=f"Trying to reconnect to {ip_port}...")
            with console.status(spinner) as status:
                result, error = run_cmd(f"adb connect {ip_port}")
                if result and "connected" in result:
                    console.print(f"[green]Reconnected to {ip_port}[/green]")
                    reconnected = True
                    # After reconnect, get actual device ID and select it
                    connected_devs = get_connected_devices()
                    if connected_devs:
                        current_device_serial = connected_devs[0] # Assuming only one reconnected
                        console.print(f"[green]Selected device: {current_device_serial}[/green]")
                        break # Successfully reconnected to one, proceed
                else:
                    console.print(f"[red]Failed to reconnect to {ip_port}: {error or 'Unknown error'}[/red]")
        if reconnected:
            return True

    # If all auto reconnect attempts fail, do pairing flow
    return connect_new_device_flow()


# -------------------------------------------------------------------
# BANNER
# -------------------------------------------------------------------
def banner():
    text = """
[bold cyan]PyADB Controller[/bold cyan]
A Tool to control Android devices wirelessly
Developer: MSI-Sirajul
    """
    console.print(Panel(text, border_style="cyan", expand=True))


# -------------------------------------------------------------------
# MAIN FEATURES
# -------------------------------------------------------------------

current_device_serial = None # Global variable to store currently selected device serial

def adb_cmd_prefix():
    """Returns the adb command prefix for the currently selected device."""
    if current_device_serial:
        return f"adb -s {current_device_serial}"
    return "adb" # Fallback if for some reason no device is selected (shouldn't happen with ensure_device_connected)


def system_info():
    spinner = Spinner("dots", text="Fetching system info...")
    with console.status(spinner) as status:
        out, error = run_cmd(f"{adb_cmd_prefix()} shell getprop")
    if error:
        console.print(Panel(f"[red]Failed to get system info: {error}[/red]", title="System Info", border_style="red"))
    else:
        console.print(Panel(out, title="System Info", border_style="green"))

def app_list():
    spinner = Spinner("dots", text="Fetching app list...")
    with console.status(spinner) as status:
        out, error = run_cmd(f"{adb_cmd_prefix()} shell pm list packages")
    if error:
        console.print(Panel(f"[red]Failed to get app list: {error}[/red]", title="App List", border_style="red"))
        return
    
    apps = out.split("\n")
    table = Table(title="Select App")
    table.add_column("No")
    table.add_column("Package")

    for i,a in enumerate(apps):
        table.add_row(str(i+1), a.replace("package:",""))

    console.print(table)

def open_app():
    spinner = Spinner("dots", text="Fetching app list...")
    with console.status(spinner) as status:
        out, error = run_cmd(f"{adb_cmd_prefix()} shell pm list packages")
    if error:
        console.print(f"[red]Failed to get app list: {error}[/red]")
        return

    apps = out.split("\n")
    if not apps:
        console.print("[red]No apps found.[/red]")
        return

    table = Table(title="Select App to Open")
    table.add_column("No")
    table.add_column("Package")

    for i,a in enumerate(apps):
        table.add_row(str(i+1), a.replace("package:",""))

    console.print(table)
    
    while True:
        try:
            choice = IntPrompt.ask("Enter number of the app to open")
            if 1 <= choice <= len(apps):
                pkg = apps[choice-1].replace("package:","")
                spinner = Spinner("dots", text=f"Opening {pkg}...")
                with console.status(spinner) as status:
                    result, error = run_cmd(f"{adb_cmd_prefix()} shell monkey -p {pkg} 1")
                if error:
                    console.print(f"[red]Failed to open app: {error}[/red]")
                else:
                    console.print("[green]App opened successfully![/green]")
                break
            else:
                console.print("[red]Invalid choice. Please enter a valid number.[/red]")
        except ValueError:
            console.print("[red]Invalid input. Please enter a number.[/red]")


def install_app():
    path = Prompt.ask("Enter APK path on your local system")
    if not os.path.exists(path):
        console.print("[red]Local APK file not found. Please check the path.[/red]")
        return
    
    spinner = Spinner("dots", text=f"Installing {os.path.basename(path)}...")
    with console.status(spinner) as status:
        result, error = run_cmd(f"{adb_cmd_prefix()} install '{path}'")
    if error:
        console.print(f"[red]Failed to install app: {error}[/red]")
    else:
        console.print("[green]App installed successfully![/green]")

def uninstall_app():
    spinner = Spinner("dots", text="Fetching app list...")
    with console.status(spinner) as status:
        out, error = run_cmd(f"{adb_cmd_prefix()} shell pm list packages")
    if error:
        console.print(f"[red]Failed to get app list: {error}[/red]")
        return

    apps = out.split("\n")
    if not apps:
        console.print("[red]No apps found.[/red]")
        return

    table = Table(title="Select App to Uninstall")
    table.add_column("No")
    table.add_column("Package")

    for i,a in enumerate(apps):
        table.add_row(str(i+1), a.replace("package:",""))

    console.print(table)
    
    while True:
        try:
            choice = IntPrompt.ask("Enter number of the app to uninstall")
            if 1 <= choice <= len(apps):
                pkg = apps[choice-1].replace("package:","")
                spinner = Spinner("dots", text=f"Uninstalling {pkg}...")
                with console.status(spinner) as status:
                    result, error = run_cmd(f"{adb_cmd_prefix()} uninstall {pkg}")
                if error:
                    console.print(f"[red]Failed to uninstall app: {error}[/red]")
                else:
                    console.print("[green]App uninstalled successfully![/green]")
                break
            else:
                console.print("[red]Invalid choice. Please enter a valid number.[/red]")
        except ValueError:
            console.print("[red]Invalid input. Please enter a number.[/red]")

def take_screenshot():
    remote_path = "/sdcard/screenshot.png"
    local_path = "screenshot.png"
    
    spinner = Spinner("dots", text="Taking screenshot...")
    with console.status(spinner) as status:
        _, error = run_cmd(f"{adb_cmd_prefix()} shell screencap -p {remote_path}")
    if error:
        console.print(f"[red]Failed to take screenshot: {error}[/red]")
        return

    spinner = Spinner("dots", text=f"Pulling screenshot to {local_path}...")
    with console.status(spinner) as status:
        _, error = run_cmd(f"{adb_cmd_prefix()} pull {remote_path} '{local_path}'")
    
    if error:
        console.print(f"[red]Failed to pull screenshot: {error}[/red]")
    else:
        console.print(f"[green]Screenshot saved to {local_path}[/green]")

def record_screen():
    remote_path = "/sdcard/record.mp4"
    local_path = "record.mp4"
    
    duration = IntPrompt.ask("Enter recording duration in seconds (max 180)", default=5)
    if not (1 <= duration <= 180):
        console.print("[red]Invalid duration. Please enter a number between 1 and 180.[/red]")
        return

    console.print(f"[yellow]Recording screen for {duration} seconds...[/yellow]")
    with console.status(f"Recording screen on device for {duration}s...") as status:
        _, error = run_cmd(f"{adb_cmd_prefix()} shell screenrecord --time-limit {duration} {remote_path}")
    
    if error:
        console.print(f"[red]Failed to record screen: {error}[/red]")
        return

    spinner = Spinner("dots", text=f"Pulling recorded video to {local_path}...")
    with console.status(spinner) as status:
        _, error = run_cmd(f"{adb_cmd_prefix()} pull {remote_path} '{local_path}'")
    
    if error:
        console.print(f"[red]Failed to pull video: {error}[/red]")
    else:
        console.print(f"[green]Video saved to {local_path}[/green]")


def file_browser():
    while True:
        path = Prompt.ask("Enter remote path to browse (/sdcard/)", default="/sdcard/")
        
        spinner = Spinner("dots", text=f"Listing files in {path}...")
        with console.status(spinner) as status:
            out, error = run_cmd(f"{adb_cmd_prefix()} shell ls -F '{path}'") # -F shows file types
        
        if error:
            console.print(f"[red]Invalid Path or permission denied: {error}[/red]")
            continue

        items = out.split("\n")
        # Filter out empty lines and . / ..
        items = [item for item in items if item and item not in ['.', '..']]

        if not items:
            console.print(f"[yellow]No items found in {path}.[/yellow]")
            continue

        table = Table(title=f"Files/Directories in {path}")
        table.add_column("No", style="cyan")
        table.add_column("Name", style="green")

        for i,f in enumerate(items):
            table.add_row(str(i+1), f)

        console.print(table)
        
        while True:
            pick = Prompt.ask("Select file/directory number, 'up' to go up, 'exit' to quit, or 'd' to download selected item")
            if pick.lower() == "exit":
                return
            if pick.lower() == "up":
                parent_path = os.path.dirname(path.rstrip('/')) # Go up one level
                if parent_path == "": parent_path = "/"
                path = parent_path
                break # Break inner loop to re-list files in new path
            
            try:
                if pick.lower() == 'd':
                    download_choice = IntPrompt.ask("Enter number of item to download")
                    if 1 <= download_choice <= len(items):
                        file_to_download = items[download_choice-1].rstrip('/') # Remove / for directories
                        remote_file_path = os.path.join(path, file_to_download).replace('\\', '/')
                        local_save_path = Prompt.ask(f"Save '{file_to_download}' as (local path)", default=file_to_download)
                        
                        spinner = Spinner("dots", text=f"Downloading '{file_to_download}'...")
                        with console.status(spinner) as status:
                            _, error = run_cmd(f"{adb_cmd_prefix()} pull '{remote_file_path}' '{local_save_path}'")
                        if error:
                            console.print(f"[red]Failed to download: {error}[/red]")
                        else:
                            console.print(f"[green]Downloaded '{file_to_download}' to '{local_save_path}'[/green]")
                    else:
                        console.print("[red]Invalid item number.[/red]")
                    continue # Continue browsing current directory
                
                # If it's a number, try to navigate into a directory
                choice_idx = int(pick) - 1
                if 0 <= choice_idx < len(items):
                    selected_item = items[choice_idx]
                    if selected_item.endswith('/'): # It's a directory
                        path = os.path.join(path, selected_item).replace('\\', '/')
                        break # Break inner loop to re-list files in new directory
                    else:
                        console.print("[yellow]Selected item is a file. Use 'd' option to download.[/yellow]")
                else:
                    console.print("[red]Invalid selection. Please enter a valid number, 'up', 'd', or 'exit'.[/red]")
            except ValueError:
                console.print("[red]Invalid input. Please enter a number, 'up', 'd', or 'exit'.[/red]")
            except Exception as e:
                console.print(f"[red]An unexpected error occurred: {e}[/red]")


def send_file():
    local = Prompt.ask("Enter Local File Path")
    if not os.path.exists(local):
        console.print("[red]Local file not found. Please check the path.[/red]")
        return

    remote = Prompt.ask("Enter Remote Path on device (e.g., /sdcard/Download/)")
    
    spinner = Spinner("dots", text=f"Sending {os.path.basename(local)} to {remote}...")
    with console.status(spinner) as status:
        result, error = run_cmd(f"{adb_cmd_prefix()} push '{local}' '{remote}'")
    
    if error:
        console.print(f"[red]Failed to send file: {error}[/red]")
    else:
        console.print("[green]File sent successfully![/green]")

def live_logs():
    console.print("[yellow]Press CTRL + C to stop live logs.[/yellow]")
    console.print(f"[cyan]Displaying logs for device: {current_device_serial}[/cyan]")
    try:
        os.system(f"{adb_cmd_prefix()} logcat")
    except KeyboardInterrupt:
        console.print("[yellow]Live logs stopped.[/yellow]")
    except Exception as e:
        console.print(f"[red]Error displaying logs: {e}[/red]")

def switch_device():
    global current_device_serial
    connected_devices = get_connected_devices()
    if not connected_devices:
        console.print("[red]No devices currently connected to switch to.[/red]")
        return
    
    selected, error = select_device_from_list()
    if selected:
        current_device_serial = selected
        console.print(f"[green]Switched to device: {current_device_serial}[/green]")
    else:
        console.print(error)


# -------------------------------------------------------------------
# MAIN MENU
# -------------------------------------------------------------------
def menu():
    options = [
        "System Info",
        "App List",
        "Open App",
        "Install App",
        "Uninstall App",
        "Take Screenshot",
        "Record Screen (Video)",
        "File Browser",
        "Send File",
        "Live Logs",
        "Switch Device", # New option
        "Connect New Device", # New option
        "Exit"
    ]

    while True:
        clear()
        banner()

        if not ensure_device_connected_and_selected():
            console.print("[red]Device not connected or selected. Please connect a device to proceed.[/red]")
            time.sleep(2)
            continue
        
        console.print(f"[bold green]Currently controlling: {current_device_serial}[/bold green]")


        table = Table(title="PyADB Menu", border_style="cyan")
        table.add_column("No")
        table.add_column("Option")

        for i,opt in enumerate(options):
            table.add_row(str(i+1), opt)

        console.print(table)

        try:
            choice = IntPrompt.ask("Select an option")

            if choice == 1: system_info()
            elif choice == 2: app_list()
            elif choice == 3: open_app()
            elif choice == 4: install_app()
            elif choice == 5: uninstall_app()
            elif choice == 6: take_screenshot()
            elif choice == 7: record_screen()
            elif choice == 8: file_browser()
            elif choice == 9: send_file()
            elif choice == 10: live_logs()
            elif choice == 11: switch_device()
            elif choice == 12: connect_new_device_flow()
            elif choice == 13: sys.exit()
            else:
                console.print("[red]Invalid choice. Please select a valid option number.[/red]")
        except ValueError:
            console.print("[red]Invalid input. Please enter a number.[/red]")
        except KeyboardInterrupt:
            console.print("[yellow]Operation cancelled by user.[/yellow]")
        except Exception as e:
            console.print(f"[red]An unexpected error occurred: {e}[/red]")


        input("\nPress Enter to continue...")

# -------------------------------------------------------------------
# STARTUP
# -------------------------------------------------------------------

clear()
check_required_packages()
banner()

# Initialize current_device_serial
current_device_serial = None
# Attempt to connect/select a device on startup
ensure_device_connected_and_selected()

menu()