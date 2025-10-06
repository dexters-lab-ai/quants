import { promises as fs } from 'fs';
import path from 'path';

async function copyAssets() {
  try {
    const srcDir = path.join(process.cwd(), 'server', 'public');
    const destDir = path.join(process.cwd(), 'dist', 'server', 'public');

    // Copy public directory if it exists
    try {
      await fs.access(srcDir);
      await fs.mkdir(path.dirname(destDir), { recursive: true });
      await fs.cp(srcDir, destDir, { recursive: true });
      console.log('Public assets copied successfully');
    } catch (err) {
      if (err.code !== 'ENOENT') {
        throw err;
      }
      console.log('No public directory found, skipping...');
    }

    // Copy any other non-TypeScript files that might be needed
    const otherFiles = [
      'package.json',
      'package-lock.json',
      '.env',
      '.env.production',
      '.env.development'
    ];

    for (const file of otherFiles) {
      try {
        await fs.copyFile(
          path.join(process.cwd(), file),
          path.join(process.cwd(), 'dist', 'server', file)
        );
        console.log(`Copied ${file} to dist/server`);
      } catch (err) {
        if (err.code !== 'ENOENT') {
          throw err;
        }
      }
    }

    console.log('Asset copy completed');
  } catch (error) {
    console.error('Error copying assets:', error);
    process.exit(1);
  }
}

copyAssets();
