with Ada.Numerics.Elementary_Functions;
with GNAT.OS_Lib;
with Interfaces;
with Glyphs;

package body Canvas is

   use Ada.Numerics.Elementary_Functions;
   use Interfaces;

   type Plane is array (0 .. Height - 1, 0 .. Width - 1) of Color;
   type Plane_Access is access Plane;
   Buf : constant Plane_Access := new Plane;

   type Byte_Array is array (Natural range <>) of Unsigned_8;
   type Byte_Access is access Byte_Array;
   Bytes : constant Byte_Access := new Byte_Array (0 .. Width * Height * 3 - 1);

   function Clamp (X : Float) return Float is
     (Float'Max (0.0, Float'Min (1.0, X)));

   function Mix (A, B : Color; T : Float) return Color is
     ((A.R + (B.R - A.R) * T, A.G + (B.G - A.G) * T, A.B + (B.B - A.B) * T));

   procedure Blend (X, Y : Integer; C : Color; A : Float) is
   begin
      if A > 0.0 and then X in 0 .. Width - 1 and then Y in 0 .. Height - 1 then
         declare
            P : Color renames Buf (Y, X);
         begin
            P.R := P.R + (C.R - P.R) * A;
            P.G := P.G + (C.G - P.G) * A;
            P.B := P.B + (C.B - P.B) * A;
         end;
      end if;
   end Blend;

   procedure Clear (C : Color) is
   begin
      for Y in Buf'Range (1) loop
         for X in Buf'Range (2) loop
            Buf (Y, X) := C;
         end loop;
      end loop;
   end Clear;

   function Lo (V : Float) return Integer is
     (Integer'Max (0, Integer (Float'Floor (V))));
   function Hi (V : Float; Limit : Integer) return Integer is
     (Integer'Min (Limit - 1, Integer (Float'Ceiling (V)) - 1));

   procedure Rect (X0, Y0, X1, Y1 : Float; C : Color; Alpha : Float := 1.0) is
      CX, CY : Float;
   begin
      if X1 <= X0 or else Y1 <= Y0 or else Alpha <= 0.0 then
         return;
      end if;
      for Y in Lo (Y0) .. Hi (Y1, Height) loop
         CY := Float'Min (Float (Y + 1), Y1) - Float'Max (Float (Y), Y0);
         for X in Lo (X0) .. Hi (X1, Width) loop
            CX := Float'Min (Float (X + 1), X1) - Float'Max (Float (X), X0);
            Blend (X, Y, C, Alpha * CX * CY);
         end loop;
      end loop;
   end Rect;

   procedure Disc (CX, CY, R : Float; C : Color; Alpha : Float := 1.0) is
      D : Float;
   begin
      for Y in Lo (CY - R - 1.0) .. Hi (CY + R + 1.0, Height) loop
         for X in Lo (CX - R - 1.0) .. Hi (CX + R + 1.0, Width) loop
            D := Sqrt ((Float (X) + 0.5 - CX) ** 2 + (Float (Y) + 0.5 - CY) ** 2);
            Blend (X, Y, C, Alpha * Clamp (R - D + 0.5));
         end loop;
      end loop;
   end Disc;

   procedure Glow (CX, CY, R : Float; C : Color; Strength : Float) is
      D2, W : Float;
   begin
      if Strength <= 0.001 then
         return;
      end if;
      for Y in Lo (CY - 2.5 * R) .. Hi (CY + 2.5 * R, Height) loop
         for X in Lo (CX - 2.5 * R) .. Hi (CX + 2.5 * R, Width) loop
            D2 := ((Float (X) + 0.5 - CX) ** 2 + (Float (Y) + 0.5 - CY) ** 2) / (R * R);
            if D2 < 6.25 then
               W := Strength * Exp (-D2);
               declare
                  P : Color renames Buf (Y, X);
               begin
                  P.R := P.R + C.R * W;
                  P.G := P.G + C.G * W;
                  P.B := P.B + C.B * W;
               end;
            end if;
         end loop;
      end loop;
   end Glow;

   procedure Glyph (X, Y : Float; Ch : Character; Scale : Float;
                    C : Color; Alpha : Float := 1.0) is
   begin
      for Row in Glyphs.Row_Index loop
         for Col in Glyphs.Col_Index loop
            if Glyphs.Lit (Ch, Row, Col) then
               Rect (X + Float (Col) * Scale, Y + Float (Row) * Scale,
                     X + Float (Col + 1) * Scale, Y + Float (Row + 1) * Scale,
                     C, Alpha);
            end if;
         end loop;
      end loop;
   end Glyph;

   procedure Text (X, Y : Float; S : String; Scale : Float;
                   C : Color; Alpha : Float := 1.0) is
      Pen : Float := X;
   begin
      for Ch of S loop
         Glyph (Pen, Y, Ch, Scale, C, Alpha);
         Pen := Pen + Advance (Scale);
      end loop;
   end Text;

   procedure Emit is
      I      : Natural := 0;
      Done   : Natural := 0;
      Wrote  : Integer;
      function To_Byte (V : Float) return Unsigned_8 is
        (Unsigned_8 (Clamp (V) * 255.0));
   begin
      for Y in 0 .. Height - 1 loop
         for X in 0 .. Width - 1 loop
            Bytes (I)     := To_Byte (Buf (Y, X).R);
            Bytes (I + 1) := To_Byte (Buf (Y, X).G);
            Bytes (I + 2) := To_Byte (Buf (Y, X).B);
            I := I + 3;
         end loop;
      end loop;
      while Done < Bytes'Length loop
         Wrote := GNAT.OS_Lib.Write
           (GNAT.OS_Lib.Standout, Bytes (Done)'Address, Bytes'Length - Done);
         if Wrote <= 0 then
            raise Program_Error with "stdout closed";
         end if;
         Done := Done + Wrote;
      end loop;
   end Emit;

end Canvas;
