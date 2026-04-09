import os
import re

ROOT_DIR = r"d:\Farmlytics-infra-gitlab - Copy\farmlytics-eks-infra"

def replace_in_file(filepath):
    try:
        with open(filepath, 'r', encoding='utf-8') as f:
            content = f.read()
    except UnicodeDecodeError:
        # Skip binary files
        return False
    except Exception as e:
        print(f"Skipping {filepath}: {e}")
        return False

    new_content = content
    # Case sensitive replacements
    new_content = new_content.replace('farmlytics', 'farmlytics')
    new_content = new_content.replace('Farmlytics', 'Farmlytics')
    new_content = new_content.replace('FARMLYTICS', 'FARMLYTICS')

    if new_content != content:
        try:
            with open(filepath, 'w', encoding='utf-8') as f:
                f.write(new_content)
            return True
        except Exception as e:
            print(f"Error writing to {filepath}: {e}")
    return False

def mass_rename():
    files_changed = 0
    # 1. Content replacement
    for root, dirs, files in os.walk(ROOT_DIR, topdown=False):
        if '.terraform' in root or '.git' in root or '__pycache__' in root:
            continue
        for file in files:
            if file.endswith(('.png', '.webp', '.mp4', '.ttf', '.woff', '.pdf', '.docx', '.lock.hcl', '.pem')):
                continue
            filepath = os.path.join(root, file)
            if replace_in_file(filepath):
                files_changed += 1
    
    # 2. File and Directory Rename
    renames = 0
    for root, dirs, files in os.walk(ROOT_DIR, topdown=False):
        if '.terraform' in root or '.git' in root or '__pycache__' in root:
            continue
        
        # rename files
        for file in files:
            if 'farmlytics' in file.lower():
                new_file = file.replace('farmlytics', 'farmlytics').replace('Farmlytics', 'Farmlytics').replace('FARMLYTICS', 'FARMLYTICS')
                os.rename(os.path.join(root, file), os.path.join(root, new_file))
                renames += 1
                
        # rename dirs
        for d in dirs:
            if 'farmlytics' in d.lower():
                new_d = d.replace('farmlytics', 'farmlytics').replace('Farmlytics', 'Farmlytics').replace('FARMLYTICS', 'FARMLYTICS')
                os.rename(os.path.join(root, d), os.path.join(root, new_d))
                renames += 1

    print(f"Content changed in {files_changed} files.")
    print(f"Renamed {renames} files/directories.")

if __name__ == "__main__":
    mass_rename()
