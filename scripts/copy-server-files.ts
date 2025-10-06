import * as fs from 'fs-extra';
import path from 'path';

async function copyServerFiles() {
  const srcDir = path.join(process.cwd(), 'server');
  const destDir = path.join(process.cwd(), 'dist', 'server');

  // Ensure destination directory exists
  await fs.ensureDir(destDir);

  // Copy all files from server to dist/server
  try {
    await fs.copy(srcDir, destDir, {
      filter: (src) => {
        // Don't copy .ts files that have been compiled to .js
        if (src.endsWith('.ts') && !src.endsWith('.d.ts')) {
          return false;
        }
        return true;
      }
    });
    console.log('Server files copied successfully');
  } catch (error) {
    console.error('Error copying server files:', error);
    process.exit(1);
  }
}

copyServerFiles().catch(console.error);
