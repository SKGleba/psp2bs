# psp2bs
build env scripts for my Playstation Vita/TV projects.

## Compatibility
Provided env manager bash scripts automate the download, build and install of VitaSDK, mepsdk, and pspsdk on the system.<br> 
These components were made to run on debian-based amd64 platforms, for incompatible hosts an alternative container-based approach can be toggled in the manager's configuration script.

## Installation
First, a proper env needs to be created for modules to work.
 - In .bashrc (or equivalent) export the variable ```PSP2BS_PATH``` to env, it should contain the path to psp2bs's root directory
 - In .bash_aliases (or equivalent) add the following alias: ```alias psp2bs="bash ${PSP2BS_PATH}/bsmgr.sh"```
### env setup (native/wsl)
Procedure for debian-based amd64 platforms.
 - Reload the current shell session
 - Run ```psp2bs install requirements``` to install required packages via apt.
### env setup (container)
Compatible with apple container and docker
 - In .bashrc (or equivalent) export the variable ```PSP2BS_CTFW``` to env, it should contain the container runner name, e.g. "docker" or "container"
   - Make sure that ```${PSP2BS_PATH}/bsctf.${PSP2BS_CTFW}.sh``` exists, e.g. "/opt/x/tools/psp2bs/bsctf.docker.sh"
   - The provided ```bsctf.docker.sh``` script is also compatible with apple container, you can rename or link it to ```bsctf.container.sh```
 - Reload the current shell session
 - Modify ```bscfg.host.sh```'s container configuration section to your preference
   - Set ```CONTAINER_PERSISTENT``` if you want to keep the container running as a service
   - Modify ```CONTAINER_IDVOLS``` to include all possible psp2bs workdirs (compile and include directories)
   - Configure ```CONTAINER_CPUS``` and ```CONTAINER_MEM```
 - Run ```psp2bs build``` (or ```psp2bs create``` if ```CONTAINER_PERSISTENT``` is set).
### component setup
Make sure that VITASDK, MEPSDK and PSPDEV env variables are set by running ```psp2bs exec env```.<br>
If any of the following installs crash or require custom modifications, you can navigate to ```${PSP2BS_PATH}/<component>_<arch>/``` and manually resume/restart the build process (see ```<COMPONENT>_INSTALL``` in ```bscfg.host.sh```).
 - Run ```psp2bs install vitasdk``` to download and install VitaSDK
 - Run ```psp2bs install mepsdk``` to download, build and install mepsdk
 - (optional) Run ```psp2bs install pspsdk``` to download, build and install the psp toolchain
### misc aliases (optional)
Here is a snippet of my .bashrc -equivalent:
```
export PSP2BS_PATH="/opt/x/tools/psp2bs"                                # psp2bs root
export PSP2BS_CTFW="container"                                          # apple container
alias psp2bs="bash ${PSP2BS_PATH}/bsmgr.sh"
alias psp2bsx="psp2bs exec"
alias psp2make="psp2bsx make"
alias psp2makej="bash ${PSP2BS_PATH}/bsmgr.sh exec 'make -j\$(nproc)'"  # correct nproc resolution
alias psp2cmake="psp2bsx cmake"
```

## Usage
The general syntax is ```psp2bs exec '<command>'```, where ```command``` will be executed in the psp2bs env.
 - It is recommended to set matching VITASDK, MEPSDK and PSPDEV env variables on the host for compatibility with IDEs and psp2bs arg-vars
 - Mind the quotation marks when invoking multiple commands at once or resolving vars

## Notes
 - (temp) ```psp2bs build``` has only been tested with apple container so far, might need slight arg tweaking
 - if mepsdk downloads break/take too long, you can cancel the install process and manually download the dependency, placing it in ```${PSP2BS_PATH}/mepsdk_<arch>/downloads/```
 - Native mode tested on a Windows 11 machine running wsl1 with debian
 - Container mode tested on a Mac M4 machine running apple container v0.4.1

