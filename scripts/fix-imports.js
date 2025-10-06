#!/usr/bin/env node
import { readFile, writeFile, readdir } from 'fs/promises';
import { join, extname } from 'path';
import { fileURLToPath } from 'url';
import { dirname } from 'path';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);

const DIST_DIR = join(__dirname, '..', 'dist', 'server');

async function processFile(filePath) {
  try {
    const content = await readFile(filePath, 'utf8');
    
    // Replace .ts imports with .js
    let newContent = content.replace(/(from\s+['"][^'"]+)\.ts(['"])/g, '$1.js$2');
    
    // Replace path aliases with relative paths
    newContent = newContent.replace(/@\//g, '');
    
    if (newContent !== content) {
      await writeFile(filePath, newContent, 'utf8');
      console.log(`✅ Fixed imports in ${filePath.replace(process.cwd(), '')}`);
    }
  } catch (error) {
    console.error(`❌ Error processing ${filePath}:`, error.message);
  }
}

async function processDirectory(directory) {
  try {
    const entries = await readdir(directory, { withFileTypes: true });
    
    for (const entry of entries) {
      const fullPath = join(directory, entry.name);
      
      if (entry.isDirectory()) {
        await processDirectory(fullPath);
      } else if (entry.isFile() && extname(entry.name) === '.js') {
        await processFile(fullPath);
      }
    }
  } catch (error) {
    console.error(`❌ Error reading directory ${directory}:`, error.message);
  }
}

console.log('🔧 Fixing import statements...');
processDirectory(DIST_DIR)
  .then(() => console.log('✨ Finished fixing imports'))
  .catch(error => console.error('❌ Failed to fix imports:', error));
