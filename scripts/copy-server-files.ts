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

    console.log(`Copying server files from ${srcDir} to ${destDir}`);
    
    // Ensure destination directory exists
    await ensureDirectoryExists(destDir);

    // Copy all files from server to dist/server
    await copyDirRecursive(srcDir, destDir);

    // Copy essential root files
    const rootFiles = [
      'package.json',
      'package-lock.json',
      '.env',
      '.env.production',
      '.env.development',
      'ecosystem.config.cjs'
    ];

    for (const file of rootFiles) {
      try {
        const srcPath = path.join(process.cwd(), file);
        const destPath = path.join(destDir, file);
        await fs.copyFile(srcPath, destPath);
        console.log(`Copied ${file} to dist/server/`);
      } catch (error: any) {
        if (error.code !== 'ENOENT') {
          throw error;
        }
        console.warn(`Skipping ${file}: not found`);
      }
    }

    // Ensure index.js exists (copy from server.js if needed)
    const indexPath = path.join(destDir, 'index.js');
    const serverPath = path.join(destDir, 'server.js');
    
    try {
      await fs.access(indexPath);
      console.log('index.js already exists');
    } catch {
      try {
        await fs.copyFile(serverPath, indexPath);
        console.log(`Created index.js from server.js`);
      } catch (error) {
        console.error('Failed to create index.js:', error);
        throw new Error('Could not create index.js entry point');
      }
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
    // Skip unnecessary directories and files
    if (['node_modules', '.git', 'dist', 'build', '.DS_Store'].includes(entry.name)) {
      continue;
    }

    const srcPath = path.join(src, entry.name);
    const destPath = path.join(dest, entry.name);
    
    if (entry.isDirectory()) {
      await ensureDirectoryExists(destPath);
      await copyDirRecursive(srcPath, destPath);
    } else {
      // Only copy non-TypeScript files (or .d.ts files)
      if (!entry.name.endsWith('.ts') || entry.name.endsWith('.d.ts')) {
        await copyFileWithDir(srcPath, destPath);
      }
    }
  }
}

// Run the copy process
copyServerFiles().catch((error) => {
  console.error('Unhandled error in copy-server-files:', error);
  process.exit(1);
});
