import os, glob

for filepath in glob.glob('lib/screens/*.dart'):
    with open(filepath, 'r', encoding='utf-8') as f:
        content = f.read()
    
    # Replace baseUrl references
    new_content = content.replace('\\${ApiService.baseUrl}', '')
    new_content = new_content.replace('${ApiService.baseUrl}', '')
    new_content = new_content.replace('ApiService.baseUrl', '""')
    
    if new_content != content:
        with open(filepath, 'w', encoding='utf-8') as f:
            f.write(new_content)
        print(f'Updated {filepath}')
