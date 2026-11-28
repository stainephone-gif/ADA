--  Кадр 1920 × 1080 и несколько примитивов со сглаживанием.
--  Готовый кадр уходит в стандартный вывод как сырые байты RGB.

package Canvas is

   Width  : constant := 1920;
   Height : constant := 1080;

   type Color is record
      R, G, B : Float;
   end record;

   function RGB (R, G, B : Natural) return Color is
     ((Float (R) / 255.0, Float (G) / 255.0, Float (B) / 255.0));

   function Mix (A, B : Color; T : Float) return Color;

   procedure Clear (C : Color);

   procedure Rect (X0, Y0, X1, Y1 : Float; C : Color; Alpha : Float := 1.0);
   procedure Disc (CX, CY, R : Float; C : Color; Alpha : Float := 1.0);
   procedure Glow (CX, CY, R : Float; C : Color; Strength : Float);

   --  Пиксельный текст: ячейка шрифта — квадрат со стороной Scale.
   procedure Glyph (X, Y : Float; Ch : Character; Scale : Float;
                    C : Color; Alpha : Float := 1.0);
   procedure Text (X, Y : Float; S : String; Scale : Float;
                   C : Color; Alpha : Float := 1.0);
   function Advance (Scale : Float) return Float is (6.0 * Scale);
   function Text_Width (S : String; Scale : Float) return Float is
     (Float (S'Length) * 6.0 * Scale - Scale);

   procedure Emit;

end Canvas;
