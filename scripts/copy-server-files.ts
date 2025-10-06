import { promises as fs } from 'fs';
import path from 'path';

async function ensureDirectoryExists(dir: string) {
  try {
    await fs.mkdir(dir, { recursive: true });
  } catch (error: any) {
    if (error.code !== 'EEXIST') {
      throw error;
    }
  }
}

async function copyFileWithDir(src: string, dest: string) {
  await ensureDirectoryExists(path.dirname(dest));
  await fs.copyFile(src, dest);
  console.log(`Copied ${path.relative(process.cwd(), src)} to ${path.relative(process.cwd(), dest)}`);
}

async function copyServerFiles() {
  try {
    const srcDir = path.join(process.cwd(), 'server');
    const destDir = path.join(process.cwd(), 'dist', 'server');

    // Ensure destination directory exists
    await ensureDirectoryExists(destDir);

    // Copy non-TypeScript files
    const entries = await fs.readdir(srcDir, { withFileTypes: true });
    
    for (const entry of entries) {
      const srcPath = path.join(srcDir, entry.name);
      const destPath = path.join(destDir, entry.name);
      
      if (entry.isDirectory()) {
        // Skip node_modules and other unnecessary directories
        if (['node_modules', '.git', 'dist', 'build'].includes(entry.name)) {
          continue;
        }
        await ensureDirectoryExists(destPath);
        await copyDirRecursive(srcPath, destPath);
      } else if (!entry.name.endsWith('.ts') || entry.name.endsWith('.d.ts')) {
        await copyFileWithDir(srcPath, destPath);
      }
    }

    // Ensure index.js exists (copy from index.js if it exists, or from server.js)
    try {
      const indexPath = path.join(destDir, 'index.js');
      const serverPath = path.join(destDir, 'server.js');
      
      // If index.js doesn't exist but server.js does, copy it
      try {
        await fs.access(indexPath);
      } catch {
        await fs.copyFile(serverPath, indexPath);
        console.log(`Created index.js from server.js`);
      }
    } catch (error) {
      console.warn('Could not ensure index.js exists:', error);
    }

    console.log('✅ Server files copied successfully');
  } catch (error) {
    console.error('❌ Error copying server files:', error);
    process.exit(1);
  }
}

async function copyDirRecursive(src: string, dest: string) {
  const entries = await fs.readdir(src, { withFileTypes: true });
  
  for (const entry of entries) {
    const srcPath = path.join(src, entry.name);
    const destPath = path.join(dest, entry.name);
    
    if (entry.isDirectory()) {
      await ensureDirectoryExists(destPath);
      await copyDirRecursive(srcPath, destPath);
    } else if (!entry.name.endsWith('.ts') || entry.name.endsWith('.d.ts')) {
      await copyFileWithDir(srcPath, destPath);
    }
  }
}

// Run the copy process
copyServerFiles().catch((error) => {
  console.error('Unhandled error in copy-server-files:', error);
  process.exit(1);
});
