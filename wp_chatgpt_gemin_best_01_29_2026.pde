import processing.video.*;
import codeanticode.syphon.*;

Capture cam;
SyphonServer syphon;

// -------------------- CONTROLS --------------------
boolean showHUD = true;
boolean showLattice = true;      // L key: grid overlay
boolean showMarker = true;       // M key: Yellow probe
boolean isPaused = false;
boolean freezeKeyHeld = false;   // so P only toggles once per press (no repeat)

int tileSize = 150;
int cropSize = 150;
int mode = 11; // p4m

// Marker position INSIDE tile (local coords)
float markerX = 0;
float markerY = 0;

float lerpX, lerpY;

// Color effect: 0=off, 1=hue wash, 2=warm, 3=cool, 4=magenta (E key)
int colorEffect = 0;
float hueAngle = 0;
// --------------------------------------------------

void setup() {
  size(1000, 800, P2D);
  pixelDensity(1);
  syphon = new SyphonServer(this, "Wallpaper_Final_Lab");

  try {
    cam = new Capture(this, 640, 480, "pipeline:avfvideosrc device-index=0");
    cam.start();
  } catch (Exception e) {
    println("Video Error: " + e.getMessage());
  }
}

void draw() {
  background(15);
  if (cam.available() && !isPaused) cam.read();
  if (cam.width == 0) return;

  // smooth camera crop
  float targetX = map(mouseX, 0, width, 0, cam.width - cropSize);
  float targetY = map(mouseY, 0, height, 0, cam.height - cropSize);
  lerpX = lerp(lerpX, targetX, 0.1);
  lerpY = lerp(lerpY, targetY, 0.1);

  // Color effect on camera feed (tint before drawing tiles)
  pushStyle();
  if (colorEffect == 1) {
    colorMode(HSB, 255);
    hueAngle = (hueAngle + 1.5) % 256;
    tint(hueAngle, 255, 255);
  } else if (colorEffect == 2) {
    tint(255, 220, 180);   // warm
  } else if (colorEffect == 3) {
    tint(180, 220, 255);   // cool
  } else if (colorEffect == 4) {
    tint(255, 200, 255);   // magenta/pink
  }

  // Router for lattice types
  if (mode <= 7 || (mode >= 10 && mode <= 12)) {
    drawSquareRectLattice(lerpX, lerpY);   // square/rect
  } else if (mode == 8 || mode == 9) {
    drawCenteredLattice(lerpX, lerpY);     // centered (cm/cmm)
  } else {
    drawHexLattice(lerpX, lerpY);          // p3/p6 family
  }

  noTint();
  colorMode(RGB, 255);
  popStyle();

  if (showHUD) drawHUD();
  syphon.sendScreen();
}

// ==================================================
// ============ SQUARE / RECT LATTICE ================
// ==================================================

void drawSquareRectLattice(float sx, float sy) {
  imageMode(CENTER);

  for (int y = 0; y <= height + tileSize; y += tileSize) {
    for (int x = 0; x <= width + tileSize; x += tileSize) {

      int col = x / tileSize;
      int row = y / tileSize;

      pushMatrix();
      translate(x, y);

      // Symmetry + tile + marker
      pushMatrix();
      applySquareSymmetry(mode, col, row);
      if (mode == 4 && abs(col) % 2 == 1)
        renderTileGlide(sx, sy);   // pg: glide = reflect + half-shift (no black strip)
      else
        renderTile(sx, sy);
      if (showMarker) drawMarkerInsideTile();
      popMatrix();

      // Lattice grid on top (bright + dark outline for visibility)
      if (showLattice) {
        noFill();
        stroke(0, 0, 0, 180);
        strokeWeight(4);
        rect(-tileSize/2, -tileSize/2, tileSize, tileSize);
        stroke(0, 255, 120);
        strokeWeight(2);
        rect(-tileSize/2, -tileSize/2, tileSize, tileSize);
      }

      popMatrix();
    }
  }
}

// ==================================================
// ============ CENTERED (RHOMBIC) LATTICE ===========
// ==================================================

void drawCenteredLattice(float sx, float sy) {
  imageMode(CENTER);

  float h = tileSize;
  float v = tileSize / 2.0;

  for (int y = 0; y <= height + v; y += v) {
    int row = round(y / v);

    for (int x = 0; x <= width + h; x += h) {
      int col = round(x / h);

      float xOff = (abs(row) % 2 == 1) ? h / 2.0 : 0;

      pushMatrix();
      translate(x + xOff, y);

      // cm / cmm style symmetry
      pushMatrix();
      if (mode == 8) {                 // cm
        if (abs(col) % 2 == 1) scale(-1, 1);
      } else if (mode == 9) {          // cmm
        if (abs(col) % 2 == 1) scale(-1, 1);
        if (abs(row) % 2 == 1) scale(1, -1);
      }

      renderTile(sx, sy);
      if (showMarker) drawMarkerInsideCenteredCell(h, v);
      popMatrix();

      // Lattice on top
      if (showLattice) {
        noFill();
        stroke(0, 0, 0, 180);
        strokeWeight(4);
        rect(-h/2, -v, h, 2*v);
        stroke(0, 255, 120);
        strokeWeight(2);
        rect(-h/2, -v, h, 2*v);
      }

      popMatrix();
    }
  }
}

// ==================================================
// ================ HEXAGONAL LATTICE ================
// ==================================================

void drawHexLattice(float sx, float sy) {
  float r = tileSize / 2.0;
  float h = sqrt(3) * r;
  float v = 1.5 * r;

  for (int row = -1; row <= height / v + 1; row++) {
    for (int col = -1; col <= width / h + 1; col++) {

      float x = col * h + ((row & 1) == 1 ? h / 2 : 0);
      float y = row * v;

      pushMatrix();
      translate(x, y);

      pushMatrix();
      int k = abs(row + col);

      // p3 family: 3-fold rotation (120° steps)
      if (mode == 13) {
        rotate((k % 3) * TWO_PI / 3.0);           // p3: rotation only
      } else if (mode == 14) {
        rotate((k % 3) * TWO_PI / 3.0);           // p3m1: 3-fold + mirror (through vertex)
        if ((k % 6) >= 3) scale(-1, 1);
      } else if (mode == 15) {
        rotate((k % 3) * TWO_PI / 3.0);           // p31m: 3-fold + mirror (through edge)
        if ((k % 6) >= 3) scale(1, -1);
      }
      // p6 family: 6-fold rotation (60° steps)
      else if (mode == 16) {
        rotate((k % 6) * PI / 3.0);
      } else if (mode == 17) {
        rotate((k % 6) * PI / 3.0);
        if (k % 2 == 1) scale(-1, 1);
      }

      drawHexTile(sx, sy);
      if (showMarker) drawMarkerInsideHex(r);
      popMatrix();

      // Lattice on top
      if (showLattice) {
        noFill();
        stroke(0, 0, 0, 180);
        strokeWeight(4);
        drawHexShape(r);
        stroke(0, 255, 120);
        strokeWeight(2);
        drawHexShape(r);
      }

      popMatrix();
    }
  }
}

// ==================================================
// ================= TILE RENDERING =================
// ==================================================

void renderTile(float sx, float sy) {
  image(cam, 0, 0, tileSize, tileSize,
        (int)sx, (int)sy,
        (int)sx + cropSize, (int)sy + cropSize);
}

// pg glide: reflect + half-period shift — draw in CORNER mode so halves fill the cell exactly (no black, no overflow)
void renderTileGlide(float sx, float sy) {
  int ss = (int)sx;
  int st = (int)sy;
  int cw = cam.width;
  int ch = cam.height;
  int halfCrop = cropSize / 2;
  // Clamp source so we never read outside camera (avoids black edges)
  int sLeft  = constrain(ss, 0, cw - cropSize);
  int sRight = constrain(ss + halfCrop, 0, cw - halfCrop);
  int sTop   = constrain(st, 0, ch - cropSize);

  pushStyle();
  imageMode(CORNER);  // (x,y) = top-left so halves align exactly with cell
  // Left half of cell <- right half of crop (we're in scale(-1,1) so it appears flipped)
  image(cam, -tileSize/2, -tileSize/2, tileSize/2, tileSize,
        sRight, sTop, halfCrop, cropSize);
  // Right half of cell <- left half of crop
  image(cam, 0, -tileSize/2, tileSize/2, tileSize,
        sLeft, sTop, halfCrop, cropSize);
  popStyle();
}

void drawHexTile(float sx, float sy) {
  float r = tileSize / 2.0;
  beginShape();
  texture(cam);
  textureMode(IMAGE);

  for (int i = 0; i < 6; i++) {
    float a = PI / 6 + TWO_PI * i / 6.0; // flat-top
    float px = cos(a) * r;
    float py = sin(a) * r;
    float tx = map(px, -r, r, sx, sx + cropSize);
    float ty = map(py, -r, r, sy, sy + cropSize);
    vertex(px, py, tx, ty);
  }
  endShape(CLOSE);
}

// ==================================================
// =================== MARKERS =======================
// ==================================================

void drawMarkerInsideTile() {
  float half = tileSize / 2.0 - 10;
  float mx = constrain(markerX, -half, half);
  float my = constrain(markerY, -half, half);

  stroke(255, 255, 0);
  strokeWeight(2);
  line(mx - 8, my, mx + 8, my);
  line(mx, my - 8, mx, my + 8);
}

void drawMarkerInsideCenteredCell(float h, float v) {
  // Keep marker inside the shown centered cell (width h, height 2v)
  float halfW = h / 2.0 - 10;
  float halfH = v - 10;

  float mx = constrain(markerX, -halfW, halfW);
  float my = constrain(markerY, -halfH, halfH);

  stroke(255, 255, 0);
  strokeWeight(2);
  line(mx - 8, my, mx + 8, my);
  line(mx, my - 8, mx, my + 8);
}

void drawMarkerInsideHex(float r) {
  // Quick safe bound: keep inside inner circle-ish region
  float bound = r * 0.55;
  float mx = constrain(markerX, -bound, bound);
  float my = constrain(markerY, -bound, bound);

  stroke(255, 255, 0);
  strokeWeight(2);
  line(mx - 8, my, mx + 8, my);
  line(mx, my - 8, mx, my + 8);
}

// ==================================================
// =================== HELPERS =======================
// ==================================================

void drawHexShape(float r) {
  beginShape();
  for (int i = 0; i < 6; i++) {
    float a = PI / 6 + TWO_PI * i / 6.0;
    vertex(cos(a) * r, sin(a) * r);
  }
  endShape(CLOSE);
}

void applySquareSymmetry(int m, int c, int r) {
  switch(m) {
    case 1: break; 
    case 2: if (abs(c + r) % 2 == 1) rotate(PI); break; 
    case 3: if (abs(c) % 2 == 1) scale(-1, 1); break;   // pm: vertical mirror (flip x on odd cols)
    case 4: if (abs(c) % 2 == 1) scale(-1, 1); break;  // pg: glide (half-shift done in renderTileGlide)
    case 5: scale((abs(c) % 2 == 0) ? 1 : -1, (abs(r) % 2 == 0) ? 1 : -1); break; 
    case 6: if (abs(c) % 2 == 1) scale(-1, 1); if (abs(r) % 2 == 1) rotate(PI); break;
    case 7: if (abs(c) % 2 == 1) scale(-1, 1); if (abs(r) % 2 == 1) scale(1, -1); if (abs(c+r)%2==1) rotate(PI); break;
    case 10: rotate(HALF_PI * (abs(c + r) % 4)); break; 
    case 11: scale((abs(c)%2==0)?1:-1, (abs(r)%2==0)?1:-1); rotate(HALF_PI*(abs(c+r)%2)); break;
    case 12: rotate(HALF_PI * (abs(c + r) % 4)); if (abs(c + r) % 2 == 1) scale(-1, 1); break;
  }
}

// ==================================================
// ====================== UI =========================
// ==================================================

void drawHUD() {
  fill(0, 200);
  noStroke();
  rect(0, height-160, 550, 160);

  fill(0, 255, 0);
  textSize(12);
  String[] names = {"p1", "p2", "pm", "pg", "pmm", "pmg", "pgg", "cm", "cmm", "p4", "p4m", "p4g", "p3", "p3m1", "p31m", "p6", "p6m"};
  text("GROUP " + mode + ": " + names[mode-1], 20, height - 135);
  text("L: GRID | M: PROBE | P: FREEZE CAMERA | E: COLOR | [ ] : TILE | Z/X: ZOOM", 20, height - 115);
  text("1-0, -/= : WALLPAPER GROUP | ARROWS: MOVE PROBE", 20, height - 95);
  String[] colorNames = {"OFF", "HUE WASH", "WARM", "COOL", "MAGENTA"};
  text("COLOR: " + colorNames[colorEffect], 20, height - 50);
  if (isPaused) {
    fill(255, 200, 0);
    text("CAMERA FROZEN (press P to unfreeze)", 20, height - 30);
    fill(0, 255, 0);  // restore green for next frame
  }
}

void keyPressed() {
  if (key == CODED) {
    if (keyCode == UP) markerY -= 5;
    if (keyCode == DOWN) markerY += 5;
    if (keyCode == LEFT) markerX -= 5;
    if (keyCode == RIGHT) markerX += 5;
  }

  if (key == 'm' || key == 'M') showMarker = !showMarker;
  if (key == 'l' || key == 'L') showLattice = !showLattice;
  if (key == 'h' || key == 'H') showHUD = !showHUD;
  if ((key == 'p' || key == 'P') && !freezeKeyHeld) {
    isPaused = !isPaused;
    freezeKeyHeld = true;
  }

  if (key >= '1' && key <= '9') mode = key - '0';
  if (key == '0') mode = 10;
  if (key == '-') mode = max(1, mode - 1);
  if (key == '=') mode = min(17, mode + 1);

  if (key == ']') { tileSize += 10; cropSize += 10; }
  if (key == '[') { tileSize = max(20, tileSize - 10); cropSize = max(20, cropSize - 10); }
  if (key == 'z' || key == 'Z') cropSize = max(20, cropSize - 5);
  if (key == 'x' || key == 'X') cropSize = min(480, cropSize + 5);

  if (key == 'e' || key == 'E') colorEffect = (colorEffect + 1) % 5;
}

void keyReleased() {
  if (key == 'p' || key == 'P') freezeKeyHeld = false;  // allow next P press to toggle freeze again
}
