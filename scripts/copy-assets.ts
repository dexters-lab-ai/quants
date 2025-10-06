import { promises as fs } from 'fs';
import path from 'path';

async function copyFileWithDir(src: string, dest: string) {
  await fs.mkdir(path.dirname(dest), { recursive: true });
  await fs.copyFile(src, dest);
  console.log(`Copied ${path.relative(process.cwd(), src)} to ${path.relative(process.cwd(), dest)}`);
}

async function copyDirRecursive(src: string, dest: string) {
  const entries = await fs.readdir(src, { withFileTypes: true });
  
  for (const entry of entries) {
    const srcPath = path.join(src, entry.name);
    const destPath = path.join(dest, entry.name);
    
    if (entry.isDirectory()) {
      await fs.mkdir(destPath, { recursive: true });
      await copyDirRecursive(srcPath, destPath);
    } else if (!entry.name.endsWith('.ts') || entry.name.endsWith('.d.ts')) {
      await copyFileWithDir(srcPath, destPath);
    }
  }
}

async function copyAssets() {
  try {
    const srcDirs = [
      path.join('server', 'public'),
      path.join('server', 'views'),
      path.join('server', 'locales')
    ];

    // Copy directories
    for (const srcDir of srcDirs) {
      const fullSrcPath = path.join(process.cwd(), srcDir);
      const destDir = path.join(process.cwd(), 'dist', 'server', srcDir);
      
      try {
        await fs.access(fullSrcPath);
        console.log(`Copying directory: ${srcDir}`);
        await copyDirRecursive(fullSrcPath, destDir);
      } catch (err) {
        if (err.code !== 'ENOENT') {
          throw err;
        }
        console.log(`Directory not found, skipping: ${srcDir}`);
      }
    }

    // Copy individual files
    const filesToCopy = [
      'package.json',
      'package-lock.json',
      '.env',
      '.env.production',
      '.env.development',
      'ecosystem.config.cjs'
    ];

    for (const file of filesToCopy) {
      try {
        await copyFileWithDir(
          path.join(process.cwd(), file),
          path.join(process.cwd(), 'dist', 'server', file)
        );
      } catch (err) {
        if (err.code !== 'ENOENT') {
          throw err;
        }
        console.log(`File not found, skipping: ${file}`);
      }
    }

    // Ensure server.js is present (copy from index.js if needed)
    try {
      const indexPath = path.join(process.cwd(), 'dist', 'server', 'index.js');
      const serverPath = path.join(process.cwd(), 'dist', 'server', 'server.js');
      
      await fs.access(indexPath);
      await copyFileWithDir(indexPath, serverPath);
    } catch (err) {
      console.warn('Could not create server.js from index.js:', err.message);
    }

    console.log('✅ Asset copy completed');
  } catch (error) {
    console.error('❌ Error copying assets:', error);
    process.exit(1);
  }
}

copyAssets();
