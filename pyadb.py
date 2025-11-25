#!/usr/bin/env python3

import os
import subprocess
import sys
import time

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

console = Console()

# ---------- UTILITY ---------- #

def run_cmd(cmd):
    try:
        result = subprocess.check_output(cmd, shell=True, stderr=subprocess.STDOUT)
        return result.decode().strip()
    except subprocess.CalledProcessError:
        return None

def clear():
    os.system("clear")

# -------------------------------------------------------------------
# AUTO CHECK + INSTALL ADB IF MISSING
# -------------------------------------------------------------------

def check_required_packages():
    console.print("[yellow]Checking required packages...[/yellow]")

    adb_exists = run_cmd("which adb")
    if not adb_exists:
        console.print("[cyan]Installing ADB tools...[/cyan]")
        install = run_cmd("pkg install -y android-tools")
        if install is None:
            console.print("[red]Failed to install required packages[/red]")
            sys.exit()
        else:
            console.print("[green]ADB Installed[/green]")


# -------------------------------------------------------------------
# DEVICE CONNECTION + AUTO RECONNECT LOGIC
# -------------------------------------------------------------------

saved_ip_path = "/data/data/com.termux/files/home/.pyadb_saved_ip"

def save_ip(ip):
    with open(saved_ip_path, "w") as f:
        f.write(ip)

def load_ip():
    if os.path.exists(saved_ip_path):
        return open(saved_ip_path).read().strip()
    return None

def device_id():
    out = run_cmd("adb devices")
    if out:
        lines = out.split("\n")
        for ln in lines:
            if "device" in ln and not ln.startswith("List"):
                return ln.split()[0]
    return None

def device_connected():
    return True if device_id() else False

def reconnect_device():
    saved = load_ip()
    if not saved:
        return False
    console.print(f"[cyan]Reconnecting to {saved}...[/cyan]")
    result = run_cmd(f"adb connect {saved}")
    return True if result and "connected" in result else False

def pairing_flow():
    console.print("[red]No device detected! Pairing required.[/red]")
    pair_code = Prompt.ask("Enter Pair Code")
    ip_port = Prompt.ask("Enter IP:Port (pairing port)")
    result = run_cmd(f"adb pair {ip_port} {pair_code}")

    if not result or "success" not in result.lower():
        console.print("[red]Pairing Failed[/red]")
        return False

    console.print("[green]Paired Successfully[/green]")

    ip = ip_port.split(":")[0]
    connect_port = Prompt.ask("Enter Connect Port (example: 5555)")
    final_addr = f"{ip}:{connect_port}"
    save_ip(final_addr)

    result2 = run_cmd(f"adb connect {final_addr}")
    if result2 and "connected" in result2:
        console.print("[green]Connected Successfully[/green]")
        return True

    console.print("[red]Connection Failed[/red]")
    return False


def ensure_device_connected():
    if device_connected():
        return True

    # Try auto reconnect using saved IP
    saved = load_ip()
    if saved:
        console.print("[yellow]Trying auto reconnect...[/yellow]")
        if reconnect_device():
            console.print("[green]Reconnected using saved IP[/green]")
            return True
        else:
            console.print("[red]Auto reconnect failed[/red]")

    # Do pairing if reconnection failed
    return pairing_flow()


# -------------------------------------------------------------------
# BANNER
# -------------------------------------------------------------------
def banner():
    text = """
[bold cyan] Reverse Shell [/bold cyan]
A Tool to controle other device
Developer: MSI-Sirajul
    """
    console.print(Panel(text, border_style="cyan", expand=True))


# -------------------------------------------------------------------
# MAIN FEATURES (unchanged)
# -------------------------------------------------------------------

def system_info():
    out = run_cmd("adb shell getprop")
    console.print(Panel(out if out else "Failed", title="System Info", border_style="green"))

def app_list():
    out = run_cmd("adb shell pm list packages")
    console.print(Panel(out if out else "Failed", title="App List", border_style="blue"))

def open_app():
    out = run_cmd("adb shell pm list packages")
    if not out:
        return console.print("[red]Failed[/red]")

    apps = out.split("\n")
    table = Table(title="Select App")
    table.add_column("No")
    table.add_column("Package")

    for i,a in enumerate(apps):
        table.add_row(str(i+1), a.replace("package:",""))

    console.print(table)
    choice = IntPrompt.ask("Enter number")
    pkg = apps[choice-1].replace("package:","")

    result = run_cmd(f"adb shell monkey -p {pkg} 1")
    console.print("[green]Success[/green]" if result else "[red]Failed[/red]")

def install_app():
    path = Prompt.ask("Enter APK path")
    result = run_cmd(f"adb install '{path}'")
    console.print("[green]Success[/green]" if result else "[red]Failed[/red]")

def uninstall_app():
    out = run_cmd("adb shell pm list packages")
    if not out:
        return console.print("[red]Failed[/red]")

    apps = out.split("\n")
    table = Table(title="Select App")
    table.add_column("No")
    table.add_column("Package")

    for i,a in enumerate(apps):
        table.add_row(str(i+1), a.replace("package:",""))

    console.print(table)
    choice = IntPrompt.ask("Enter number")
    pkg = apps[choice-1].replace("package:","")

    result = run_cmd(f"adb uninstall {pkg}")
    console.print("[green]Success[/green]" if result else "[red]Failed[/red]")

def camera_picture():
    console.print("[cyan]1) Back Camera[/cyan]")
    console.print("[cyan]2) Front Camera[/cyan]")
    cam = IntPrompt.ask("Choose")
    run_cmd("adb shell input keyevent 27")

    img = run_cmd("adb shell ls /sdcard/DCIM/Camera | tail -n 1")
    if img:
        run_cmd(f"adb pull /sdcard/DCIM/Camera/{img}")
        console.print("[green]Image Saved[/green]")
    else:
        console.print("[red]Failed[/red]")

def camera_video():
    console.print("[yellow]Recording video...[/yellow]")
    run_cmd("adb shell screenrecord --time-limit 5 /sdcard/record.mp4")
    run_cmd("adb pull /sdcard/record.mp4")
    console.print("[green]Video Saved[/green]")

def file_browser():
    while True:
        path = Prompt.ask("Enter remote path (/sdcard/)")
        out = run_cmd(f"adb shell ls '{path}'")
        if not out:
            console.print("[red]Invalid Path[/red]")
            continue

        table = Table(title=f"Files in {path}")
        table.add_column("No")
        table.add_column("Name")

        items = out.split("\n")
        for i,f in enumerate(items):
            table.add_row(str(i+1), f)

        console.print(table)
        pick = Prompt.ask("Select file or type exit")
        if pick == "exit":
            return

        file = items[int(pick)-1]
        run_cmd(f"adb pull '{path}/{file}'")
        console.print("[green]Downloaded[/green]")

def send_file():
    local = Prompt.ask("Local File Path")
    remote = Prompt.ask("Remote Path")
    result = run_cmd(f"adb push '{local}' '{remote}'")
    console.print("[green]Success[/green]" if result else "[red]Failed[/red]")

def live_logs():
    console.print("[yellow]Press CTRL + C to stop[/yellow]")
    os.system("adb logcat")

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
        "Camera Picture",
        "Camera Video Recording",
        "File Browser",
        "Send File",
        "Live Logs",
        "Exit"
    ]

    while True:
        clear()
        banner()

        if not ensure_device_connected():
            console.print("[red]Device not connected![/red]")
            time.sleep(2)
            continue

        table = Table(title="pyADB Menu", border_style="cyan")
        table.add_column("No")
        table.add_column("Option")

        for i,opt in enumerate(options):
            table.add_row(str(i+1), opt)

        console.print(table)

        choice = IntPrompt.ask("Select")

        if choice == 1: system_info()
        elif choice == 2: app_list()
        elif choice == 3: open_app()
        elif choice == 4: install_app()
        elif choice == 5: uninstall_app()
        elif choice == 6: camera_picture()
        elif choice == 7: camera_video()
        elif choice == 8: file_browser()
        elif choice == 9: send_file()
        elif choice == 10: live_logs()
        elif choice == 11: sys.exit()

        input("\nPress Enter to continue...")

# -------------------------------------------------------------------
# STARTUP
# -------------------------------------------------------------------

clear()
check_required_packages()
banner()

ensure_device_connected()
menu()
