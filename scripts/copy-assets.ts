import { promises as fs } from 'fs';
import path from 'path';

async function ensureDirectoryExists(dir: string): Promise<void> {
  try {
    await fs.mkdir(dir, { recursive: true });
  } catch (error: unknown) {
    if (error instanceof Error && 'code' in error && error.code !== 'EEXIST') {
      throw error;
    }
  }
}

async function copyFileWithDir(src: string, dest: string): Promise<void> {
  await ensureDirectoryExists(path.dirname(dest));
  await fs.copyFile(src, dest);
  console.log(`Copied ${path.relative(process.cwd(), src)} to ${path.relative(process.cwd(), dest)}`);
}

async function copyAssets() {
  try {
    const srcDir = path.join(process.cwd(), 'public');
    const destDir = path.join(process.cwd(), 'dist/client');

    console.log(`Copying assets from ${srcDir} to ${destDir}`);

    // Ensure source directory exists
    try {
      await fs.access(srcDir);
    } catch (error: unknown) {
      console.warn(`Source directory ${srcDir} does not exist, skipping asset copy`);
      return;
    }

    // Ensure destination directory exists
    await ensureDirectoryExists(destDir);

    // Copy all files from public to dist/client
    const entries = await fs.readdir(srcDir, { withFileTypes: true });

    for (const entry of entries) {
      const srcPath = path.join(srcDir, entry.name);
      const destPath = path.join(destDir, entry.name);

      if (entry.isDirectory()) {
        await ensureDirectoryExists(destPath);
        await copyDirRecursive(srcPath, destPath);
      } else {
        await copyFileWithDir(srcPath, destPath);
      }
    }

    console.log('✅ Assets copied successfully');
  } catch (error: unknown) {
    console.error('❌ Error copying assets:');
    if (error instanceof Error) {
      console.error(error.message);
      if (error.stack) {
        console.error(error.stack);
      }
    } else {
      console.error('Unknown error occurred');
    }
    process.exit(1);
  }
}

async function copyDirRecursive(src: string, dest: string): Promise<void> {
  const entries = await fs.readdir(src, { withFileTypes: true });

  for (const entry of entries) {
    const srcPath = path.join(src, entry.name);
    const destPath = path.join(dest, entry.name);

    if (entry.isDirectory()) {
      await ensureDirectoryExists(destPath);
      await copyDirRecursive(srcPath, destPath);
    } else {
      await copyFileWithDir(srcPath, destPath);
    }
  }
}

// Run the copy process
copyAssets().catch((error: unknown) => {
  console.error('Unhandled error in copy-assets:');
  if (error instanceof Error) {
    console.error(error.message);
    if (error.stack) {
      console.error(error.stack);
    }
  } else {
    console.error('Unknown error occurred');
  }
  process.exit(1);
});