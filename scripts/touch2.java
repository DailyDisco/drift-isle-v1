// Two-pointer touchscreen injector for the Phase 3 touch probes (run via app_process from adb
// shell; the shell uid holds INJECT_EVENTS, so no root is needed). It exists because the Android
// 16 policy on the tablet closed /dev/input/* to the shell user, which broke the sendevent path
// in scripts/touch2_probe.py: `getevent -pl` can no longer even open the real touchscreen node.
//
// Semantics match the sendevent script it replaces: finger A down and HELD in the move half,
// finger B down at the target, dragged sideways in `steps` moves, B up, then A up, for `rounds`
// rounds. Coordinates are display pixels (no getevent scaling). Verdicts still come from the
// engine's own --touchlog lines, not from this program.
//
//   adb shell CLASSPATH=/data/local/tmp/touch2.jar app_process / com.hermes.touch2 \
//       AX AY BX BY DRAG_PX STEPS ROUNDS STEP_MS
//
// MotionEvent.obtain (the multi-pointer form) and InputManager.injectInputEvent are @hide in the
// SDK stub jar, so they are reached by reflection; the shell uid is exempt from the hidden-API
// policy, which is why this runs where a normal app could not.

import android.view.MotionEvent;

import java.lang.reflect.Array;
import java.lang.reflect.Method;

public class touch2 {
    // Android MotionEvent actions: DOWN=0 UP=1 MOVE=2, POINTER_DOWN=5, POINTER_UP=6 (NOT 6/7 - the
    // dispatcher reads a 6 as POINTER_UP and drops the whole rest of the gesture as inconsistent).
    static final int DOWN = 0, UP = 1, MOVE = 2, P_DOWN = 5, P_UP = 6;
    static final int SOURCE_TOUCHSCREEN = 0x00001002;

    static Object im;                 // InputManager
    static Method inject, obtainM, recycleM;
    static Class<?> ppC, pcC;
    static MotionEvent last;          // recycle the previous event when the next one is created

    public static void main(String[] args) throws Exception {
        if (args.length < 8) {
            System.out.println("usage: AX AY BX BY DRAG_PX STEPS ROUNDS STEP_MS");
            System.exit(2);
        }
        float ax = Float.parseFloat(args[0]), ay = Float.parseFloat(args[1]);
        float bx = Float.parseFloat(args[2]), by = Float.parseFloat(args[3]);
        float drag = Float.parseFloat(args[4]);
        int steps = Integer.parseInt(args[5]);
        int rounds = Integer.parseInt(args[6]);
        long ms = Long.parseLong(args[7]);
        // Optional finger-A target: when present, A is pushed to (ax2, ay2) right after B lands,
        // so the walk is real (the stick is held off-centre) for the rest of the round. A tap test
        // pairs DRAG_PX=0 with this: walk engaged + a zero-distance press-release on a button.
        boolean shifted = args.length >= 10;
        float ax2 = shifted ? Float.parseFloat(args[8]) : ax, ay2 = shifted ? Float.parseFloat(args[9]) : ay;

        // InputManager via the system context (no Activity needed under app_process).
        Class.forName("android.os.Looper").getMethod("prepareMainLooper").invoke(null);
        Class<?> atCls = Class.forName("android.app.ActivityThread");
        Object at = atCls.getMethod("systemMain").invoke(null);
        Object ctx = atCls.getMethod("getSystemContext").invoke(at);
        im = ctx.getClass().getMethod("getSystemService", String.class).invoke(ctx, "input");
        inject = im.getClass().getMethod("injectInputEvent",
                Class.forName("android.view.InputEvent"), int.class);

        obtainM = MotionEvent.class.getMethod("obtain",
                long.class, long.class, int.class, int.class,
                Class.forName("[Landroid.view.MotionEvent$PointerProperties;"),
                Class.forName("[Landroid.view.MotionEvent$PointerCoords;"),
                int.class, int.class, float.class, float.class,
                int.class, int.class, int.class, int.class);
        recycleM = MotionEvent.class.getMethod("recycle");
        ppC = Class.forName("android.view.MotionEvent$PointerProperties");
        pcC = Class.forName("android.view.MotionEvent$PointerCoords");

        for (int r = 0; r < rounds; r++) {
            long t0 = android.os.SystemClock.uptimeMillis();
            send(t0, android.os.SystemClock.uptimeMillis(), DOWN, ax, ay, 0, 0, false); sleep(ms);
            send(t0, android.os.SystemClock.uptimeMillis(), P_DOWN | (1 << 8), ax, ay, bx, by, true);  sleep(ms);
            if (shifted) {
                send(t0, android.os.SystemClock.uptimeMillis(), MOVE, ax2, ay2, bx, by, true); sleep(ms);
                ax = ax2; ay = ay2;
            }
            for (int i = 1; i <= steps; i++) {
                send(t0, android.os.SystemClock.uptimeMillis(), MOVE | (1 << 8), ax, ay, bx + drag * i / steps, by, true);
                sleep(ms);
            }
            send(t0, android.os.SystemClock.uptimeMillis(), P_UP | (1 << 8), ax, ay, bx + drag, by, true); sleep(ms);
            send(t0, android.os.SystemClock.uptimeMillis(), UP, ax, ay, 0, 0, false);    sleep(ms * 4);
        }
        System.out.println("INJECT OK rounds=" + rounds);
    }

    static void sleep(long ms) { try { Thread.sleep(ms); } catch (InterruptedException e) { } }

    static void send(long t0, long te, int action,
                     float ax, float ay, float bx, float by, boolean two) throws Exception {
        int count = two ? 2 : 1;
        Object pps = Array.newInstance(ppC, count);
        Object pcs = Array.newInstance(pcC, count);
        for (int i = 0; i < count; i++) {
            Object pp = ppC.getDeclaredConstructor().newInstance();
            ppC.getField("id").setInt(pp, i);
            ppC.getField("toolType").setInt(pp, 1);        // TOOL_TYPE_FINGER
            Object pc = pcC.getDeclaredConstructor().newInstance();
            pcC.getField("x").setFloat(pc, i == 0 ? ax : bx);
            pcC.getField("y").setFloat(pc, i == 0 ? ay : by);
            pcC.getField("pressure").setFloat(pc, 1.0f);
            pcC.getField("size").setFloat(pc, 1.0f);
            Array.set(pps, i, pp);
            Array.set(pcs, i, pc);
        }
        MotionEvent ev = (MotionEvent) obtainM.invoke(null, t0, te, action, count, pps, pcs,
                0, 0, 1f, 1f, -1, 0, SOURCE_TOUCHSCREEN, 0);
        inject.invoke(im, ev, 0);                          // INJECT_INPUT_EVENT_MODE_ASYNC
        if (last != null) recycleM.invoke(last);
        last = ev;
    }
}