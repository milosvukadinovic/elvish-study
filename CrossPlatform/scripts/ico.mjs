const pngSignature = "89504e470d0a1a0a";

export function makeICO(images) {
    const directory = Buffer.alloc(6 + 16 * images.length);
    directory.writeUInt16LE(1, 2);
    directory.writeUInt16LE(images.length, 4);
    let offset = directory.length;
    for (const [index, png] of images.entries()) {
        if (png.length < 26 || png.subarray(0, 8).toString("hex") !== pngSignature) {
            throw new Error("Expected a PNG icon layer.");
        }
        const size = png.readUInt32BE(16);
        if (!size || size > 256 || png.readUInt32BE(20) !== size) {
            throw new Error("ICO layers must be square and at most 256 pixels.");
        }
        const row = 6 + 16 * index;
        directory[row] = size === 256 ? 0 : size;
        directory[row + 1] = directory[row];
        directory.writeUInt16LE(1, row + 4);
        directory.writeUInt16LE(32, row + 6);
        directory.writeUInt32LE(png.length, row + 8);
        directory.writeUInt32LE(offset, row + 12);
        offset += png.length;
    }
    return Buffer.concat([directory, ...images]);
}
