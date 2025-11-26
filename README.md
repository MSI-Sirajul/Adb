# Auto GitHub Pusher Pro (v5.0)

![Bash](https://img.shields.io/badge/Language-Bash-4EAA25?style=for-the-badge&logo=gnu-bash&logoColor=white)
![Platform](https://img.shields.io/badge/Platform-Termux%20%7C%20Linux-black?style=for-the-badge&logo=linux&logoColor=white)
![Version](https://img.shields.io/badge/Version-5.0%20(Cinematic)-blue?style=for-the-badge)
![Maintenance](https://img.shields.io/badge/Maintained-Yes-green?style=for-the-badge)

> **The ultimate automation tool to manage, create, and push GitHub repositories with a single click.**  
> *Featuring a Step-by-Step Cinematic UI and Smart Connectivity Protection.*

---

## 📖 Overview

**Auto GitHub Pusher Pro** is a robust CLI (Command Line Interface) tool designed for **Termux** and **Linux** users. It automates the entire Git workflow—initializing repositories, handling commits, creating remote repositories on GitHub, and pushing code—all wrapped in a beautiful, animated visual interface.

Whether you are online or offline, this tool manages the state, waits for connections, and ensures your code reaches GitHub safely without memorizing complex Git commands.

---

## ✨ Key Features

| Feature | Description |
| :--- | :--- |
| **🎬 Cinematic UI** | A clean, step-by-step visual experience (Analysis → Scanning → Processing → Summary). |
| **🤖 Smart Automation** | Automatically installs `git` and `gh` (GitHub CLI) if missing. |
| **📱 OS Detection** | Automatically detects if you are running on **Android (Termux)** or **Linux Distros**. |
| **🌐 Connectivity Guard** | Smart offline detection. It pauses and waits (30s loop) until the internet is back. |
| **📂 Flexible Selection** | Push the *Current Directory* or select any custom *Project Path* dynamically. |
| **🛡️ Safe Push** | Handles merge conflicts automatically and ensures authentication before pushing. |
| **📊 Project Analysis** | Scans and displays total file and folder counts before uploading. |

---

## 📸 Preview (Terminal UI)

The tool provides a segmented visual experience:

1.  **Step 1:** 🧐 **Analysis** (Checks file stats)
2.  **Step 2:** 📡 **Scanning** (Progress bars for files/folders)
3.  **Step 3:** ☁️ **GitHub Process** (Init, Auth, Commit, Repo Creation, Push)
4.  **Step 4:** 🎉 **Success Summary** (Final report with Repo URL)

---

## 🛠️ Installation

### 1. Clone the Repository
Open your terminal (Termux or Linux) and run:

```bash
git clone https://github.com/MSI-sirajul/Auto-Pusher-Pro.git
```

### 2. Enter Directory
```bash
cd Auto-Pusher-Pro
```

### 3. Grant Permission
```bash
chmod +x autopush_v5.sh
```

### 4. Run the Tool
```bash
./autopush_v5.sh
```

> **Pro Tip:** Move it to your bin folder to run it from anywhere!
> `mv autopush_v5.sh $PREFIX/bin/autopush` (Termux) or `sudo mv autopush_v5.sh /usr/local/bin/autopush` (Linux).
> Then just type `autopush` to start.

---

## 🚀 Usage Guide

When you run the script, you will see a beautiful menu:

```text
╔════════════════════════════════════╗
║      Select Action to Push         ║
╚════════════════════════════════════╝
  ⟨01⟩ This Project ⟩ (Current Folder)
  ⟨02⟩ Other Project
  ⟨03⟩ Exit Tool
```

### Option 1: This Project
*   Select this if you are already inside the folder you want to upload.
*   The tool will immediately start the **Cinematic Process** and push the code.

### Option 2: Other Project
*   **Termux:** It will ask for the Project Name (assumes the folder is in `$HOME`).
*   **Linux:** It will ask for the Full Path of the project.
*   Once entered, it clears the screen and begins the upload process.

---

## ⚙️ Requirements

The script automatically checks and installs these, but you should have:
*   **Internet Connection** (Required for pushing).
*   **GitHub Account** (You will need to login once via `gh auth login`).

---

## 👨‍💻 Developer Info

*   **Developer:** MD Sirajul Islam
*   **GitHub:** [@MSI-sirajul](https://github.com/MSI-sirajul)
*   **Project Status:** Active (v5.0)

---

## 🤝 Contributing

Contributions, issues, and feature requests are welcome!
Feel free to check the [issues page](https://github.com/MSI-sirajul/Auto-Pusher-Pro/issues).

1.  Fork the Project
2.  Create your Feature Branch (`git checkout -b feature/AmazingFeature`)
3.  Commit your Changes (`git commit -m 'Add some AmazingFeature'`)
4.  Push to the Branch (`git push origin feature/AmazingFeature`)
5.  Open a Pull Request

---

<div align="center">
  <b>Made with ❤️ by MD Sirajul Islam</b><br>
  <i>Don't forget to star ⭐ the repository if you found it useful!</i>
</div>
```
