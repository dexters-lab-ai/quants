import { promises as fs, existsSync } from 'fs';
import * as path from 'path';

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

async function copyDirRecursive(src: string, dest: string, exclude: string[] = []) {
  const entries = await fs.readdir(src, { withFileTypes: true });
  
  for (const entry of entries) {
    // Skip excluded directories/files
    if (['node_modules', '.git', 'dist', 'build', '.DS_Store', ...exclude].includes(entry.name)) {
      console.log(`Skipping: ${entry.name}`);
      continue;
    }

    const srcPath = path.join(src, entry.name);
    const destPath = path.join(dest, entry.name);
    
    if (entry.isDirectory()) {
      await ensureDirectoryExists(destPath);
      await copyDirRecursive(srcPath, destPath, exclude);
    } else {
      // Always copy .d.ts files, skip .ts files that aren't .d.ts, and copy all other files
      if (entry.name.endsWith('.d.ts') || !entry.name.endsWith('.ts')) {
        await copyFileWithDir(srcPath, destPath);
      }
    }
  }
}

async function copyServerFiles() {
  try {
    const srcDir = path.join(process.cwd(), 'server');
    const destDir = path.join(process.cwd(), 'dist', 'server');

    console.log(`Copying server files from ${srcDir} to ${destDir}`);
    
    // Ensure destination directory exists
    await ensureDirectoryExists(destDir);

    // Copy all files from server to dist/server, excluding common directories
    await copyDirRecursive(srcDir, destDir, [
      'node_modules',
      '__tests__',
      'test',
      'coverage',
      '.github',
      '.vscode'
    ]);

    // Copy essential root files
    const rootFiles = [
      'package.json',
      'package-lock.json',
      '.env',
      '.env.production',
      '.env.development',
      '.env.local',
      'ecosystem.config.cjs'
    ];

    // Handle compiled .js and .d.ts files
    const compiledDirs = [
      'server',
      'routes',
      'services',
      'directors',
      'workers'
    ];

    // Copy compiled files from dist/server/server to dist/server
    for (const dir of compiledDirs) {
      const srcPath = path.join(process.cwd(), 'dist', 'server', 'server', dir);
      const destPath = path.join(process.cwd(), 'dist', 'server', dir);
      
      try {
        if (existsSync(srcPath)) {
          await copyDirRecursive(srcPath, destPath);
          console.log(`✅ Copied compiled ${dir} directory`);
        }
      } catch (error: any) {
        console.warn(`⚠️  Could not copy ${dir} directory:`, error.message);
      }
    }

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

// Run the copy process
copyServerFiles().catch((error) => {
  console.error('Unhandled error in copy-server-files:', error);
  process.exit(1);
});