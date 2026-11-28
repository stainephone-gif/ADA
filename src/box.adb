with Ada.Numerics;
with Ada.Numerics.Elementary_Functions;
with Ada.Strings.Fixed;
with Bernoulli;
with Canvas;
with Score;

package body Box is

   use Ada.Numerics.Elementary_Functions;
   use Canvas;
   use Score;

   --  Геометрия.
   Comb_X     : constant Float := 640.0;   --  линия касания штифта и язычка
   Step_W     : constant Float := 48.0;
   Roll_Right : constant Float := 1840.0;
   Top        : constant Float := 170.0;
   Row_H      : constant Float := 34.0;
   Gap        : constant Float := 20.0;    --  промежуток между регистрами
   Plate_X    : constant Float := 150.0;
   Tooth_Max  : constant Float := 430.0;

   --  Цвета.
   Background : constant Color := RGB (9, 11, 16);
   Roll_Bg    : constant Color := RGB (13, 16, 23);
   Row_Line   : constant Color := RGB (24, 28, 38);
   Step_Line  : constant Color := RGB (19, 22, 31);
   Phrase_Ln  : constant Color := RGB (38, 44, 60);
   Plate      : constant Color := RGB (28, 32, 42);
   Tooth_Idle : constant Color := RGB (86, 93, 110);
   Tooth_Hot  : constant Color := RGB (255, 222, 160);
   Brass      : constant Color := RGB (226, 172, 76);
   Brass_Hot  : constant Color := RGB (255, 226, 160);
   Steel      : constant Color := RGB (112, 182, 204);
   Steel_Hot  : constant Color := RGB (200, 240, 255);
   Dim        : constant Color := RGB (66, 74, 92);
   Faint      : constant Color := RGB (40, 46, 60);
   Unplayed   : constant Color := RGB (60, 68, 86);
   Ink        : constant Color := RGB (186, 192, 206);
   Contact    : constant Color := RGB (54, 62, 80);

   Two_Pi : constant Float := 2.0 * Ada.Numerics.Pi;

   function Row_Y (P : Pitch) return Float is
     (Top + Float (Pitch'Last - P) * Row_H + Row_H / 2.0
      + (if P in Low_Register then Gap else 0.0));

   Bottom : constant Float := Row_Y (Pitch'First) + Row_H / 2.0;

   --  Нормированная высота 0.0 (самый низкий язычок) .. 1.0 (самый высокий).
   function Height_Of (P : Pitch) return Float is
     (Log (Frequency (P) / Frequency (Pitch'First))
      / Log (Frequency (Pitch'Last) / Frequency (Pitch'First)));

   --  Длина язычка обратно пропорциональна корню из частоты.
   function Tooth_Length (P : Pitch) return Float is
     (Float'Rounding (Tooth_Max * Sqrt (Frequency (Pitch'First) / Frequency (P))));

   --  Сколько секунд звенит язычок: низкие дольше.
   function Decay (P : Pitch) return Float is (2.6 - 1.6 * Height_Of (P));

   --  Видимая частота колебания язычка, Гц.
   function Wobble (P : Pitch) return Float is (2.2 + 4.5 * Height_Of (P));

   function Clamp (X : Float) return Float is
     (Float'Max (0.0, Float'Min (1.0, X)));

   function Wrap (X : Float) return Float is
     (X - Float (Degrees) * Float'Floor (X / Float (Degrees)));

   --  Сколько шагов прошло с тех пор, как штифт на угле D прошёл гребёнку.
   function Age (D : Degree; Position : Float) return Float is
     (Wrap (Position - Float (D)));

   --  Огибающая удара: мягкая атака, экспоненциальное затухание.
   function Ring (Age_Steps, Tau : Float) return Float is
      T : constant Float := Age_Steps * Seconds_Per_Step;
   begin
      if T > 8.0 * Tau then
         return 0.0;
      end if;
      return Clamp (T / 0.06) * Exp (-T / Tau);
   end Ring;

   function Image (N : Natural) return String is
     (Ada.Strings.Fixed.Trim (Natural'Image (N), Ada.Strings.Left));

   function Zero_Padded (N : Natural) return String is
      S : constant String := Image (N);
   begin
      return (1 .. 3 - S'Length => '0') & S;
   end Zero_Padded;

   --  Расстояние до гребёнки в шагах: отрицательное — штифт только что прошёл.
   function Ahead (D : Degree; Position : Float) return Float is
      A : constant Float := Age (D, Position);
   begin
      return (if A < 2.0 then -A else Float (Degrees) - A);
   end Ahead;

   --  Подпись «B» с индексом.
   procedure Label (X, Y : Float; N : Bernoulli.Index; Scale : Float;
                    C : Color; Alpha : Float; Width : out Float) is
      Idx : constant String := Image (Natural (N));
      Sub : constant Float  := Float'Rounding (Scale * 0.66);
   begin
      Glyph (X, Y, 'B', Scale, C, Alpha);
      Text (X + 6.0 * Scale, Y + 7.0 * Scale - 5.0 * Sub, Idx, Sub, C, Alpha);
      Width := 6.0 * Scale + Text_Width (Idx, Sub);
   end Label;

   ------------------------------------------------------------------------

   procedure Draw_Roll (Position : Float; Pins : Pin_Array) is
      Base : constant Float := Float'Floor (Position);
      X    : Float;
      W    : Float;
   begin
      Rect (Comb_X, Top - 10.0, Roll_Right + 40.0, Bottom + 10.0, Roll_Bg);

      for P in Pitch loop
         Rect (Comb_X, Row_Y (P) - 0.5, Roll_Right + 40.0, Row_Y (P) + 0.5, Row_Line);
      end loop;

      --  Границы шагов — между штифтами.
      for K in -1 .. 26 loop
         X := Comb_X + (Base + Float (K) + 0.5 - Position) * Step_W;
         if X > Comb_X then
            Rect (X - 0.5, Top - 10.0, X + 0.5, Bottom + 10.0, Step_Line);
         end if;
      end loop;

      --  Начала фраз и подписи над валиком.
      for N in Bernoulli.Index loop
         declare
            Ph : constant Phrase := Phrase_Of (N);
            A  : constant Float  := Ahead (Ph.Start, Position);
            Fade : Float;
         begin
            X := Comb_X + A * Step_W;
            if X > Comb_X - 60.0 and then X < Roll_Right + 60.0 then
               Fade := Clamp ((Roll_Right + 20.0 - X) / (3.0 * Step_W))
                 * Clamp ((X - Comb_X + 50.0) / 60.0);
               if X - Step_W / 2.0 > Comb_X then
                  Rect (X - Step_W / 2.0 - 0.5, Top - 10.0,
                        X - Step_W / 2.0 + 0.5, Bottom + 10.0, Phrase_Ln);
               end if;
               Label (X - 9.0, 122.0, N, 3.0,
                      (if Bernoulli.Is_Zero (N) then Faint else Dim), Fade, W);
               if Natural (N) = 8 then
                  --  B8 = -1/30: число из «Примечания G» Лавлейс (1843).
                  Text (X - 9.0, 96.0, "NOTE G", 2.0, Brass, 0.8 * Fade);
               end if;
            end if;
         end;
      end loop;

      --  Штифты.
      for P of Pins loop
         declare
            A : constant Float := Ahead (P.At_Degree, Position);
            E : constant Float :=
              (if A <= 0.0 then Ring (-A, 0.5) else 0.0);
            Alpha : Float;
            Base_C, Hot_C : Color;
         begin
            X := Comb_X + A * Step_W;
            if X > Comb_X - 14.0 and then X < Roll_Right + 30.0 then
               Alpha := Clamp ((Roll_Right + 20.0 - X) / (3.0 * Step_W))
                 * Clamp ((X - Comb_X + 14.0) / 14.0);
               if P.Kind = Numerator then
                  Base_C := Brass;
                  Hot_C  := Brass_Hot;
               else
                  Base_C := Steel;
                  Hot_C  := Steel_Hot;
               end if;
               Disc (X, Row_Y (P.Note), 8.5, Mix (Base_C, Hot_C, E), Alpha);
            end if;
         end;
      end loop;

      --  Валик уходит в темноту справа.
      for I in 0 .. 39 loop
         Rect (Roll_Right + 40.0 - Float (I + 1) * 4.0, Top - 11.0,
               Roll_Right + 40.0 - Float (I) * 4.0, Bottom + 11.0,
               Background, Clamp (1.0 - Float (I) / 40.0) ** 1.5);
      end loop;
   end Draw_Roll;

   ------------------------------------------------------------------------

   procedure Draw_Comb (Position : Float; Pins : Pin_Array) is
      Last_Age : array (Pitch) of Float := [others => Float'Last];
      A        : Float;
   begin
      for P of Pins loop
         A := Age (P.At_Degree, Position);
         if A < Last_Age (P.Note) then
            Last_Age (P.Note) := A;
         end if;
      end loop;

      --  Основание гребёнки — ступенчатая пластина.
      for P in Pitch loop
         Rect (Plate_X, Row_Y (P) - Row_H / 2.0,
               Comb_X - 6.0 - Tooth_Length (P) + 2.0, Row_Y (P) + Row_H / 2.0,
               Plate);
      end loop;
      Rect (Plate_X, Row_Y (Low_Register'Last) - Row_H / 2.0 - Gap,
            Comb_X - 6.0 - Tooth_Length (High_Register'First) + 2.0,
            Row_Y (Low_Register'Last) - Row_H / 2.0, Plate);

      for P in Pitch loop
         declare
            Len  : constant Float := Tooth_Length (P);
            X0   : constant Float := Comb_X - 6.0 - Len;
            X1   : constant Float := Comb_X - 6.0;
            Y    : constant Float := Row_Y (P);
            T    : constant Float := Last_Age (P) * Seconds_Per_Step;
            E    : constant Float := Ring (Last_Age (P), Decay (P));
            Amp  : constant Float := 6.0 * E * Sin (Two_Pi * Wobble (P) * T);
            Col  : constant Color := Mix (Tooth_Idle, Tooth_Hot, E);
            XA, U, DY : Float;
         begin
            --  Цифра, которую играет этот язычок.
            Glyph (X0 - 20.0, Y - 7.0, Character'Val (48 + Natural (P) mod 10),
                   2.0, Mix (Dim, Tooth_Hot, E));

            if abs Amp < 0.05 then
               Rect (X0, Y - 10.0, X1, Y + 10.0, Col);
            else
               XA := X0;
               while XA < X1 loop
                  U  := (XA + 1.0 - X0) / Len;
                  DY := Amp * U * U;
                  Rect (XA, Y - 10.0 + DY, Float'Min (XA + 2.0, X1), Y + 10.0 + DY, Col);
                  XA := XA + 2.0;
               end loop;
            end if;
            Glow (X1, Y + Amp, 20.0, Tooth_Hot, 0.45 * E);
         end;
      end loop;

      Rect (Comb_X - 3.5, Top - 10.0, Comb_X - 2.5, Bottom + 10.0, Contact);
   end Draw_Comb;

   ------------------------------------------------------------------------

   procedure Draw_Value (Position : Float) is
      Scale : constant Float := 7.0;
      Y     : constant Float := 930.0;
      Step  : constant Natural := Natural (Float'Floor (Position)) mod Degrees;
      Pen   : Float := 80.0;
      W     : Float;
   begin
      for N in Bernoulli.Index loop
         declare
            Ph    : constant Phrase := Phrase_Of (N);
            First : constant Natural := Natural (Ph.Start);
         begin
            if Step in First .. First + Ph.Length - 1 then
               declare
                  Alpha : constant Float :=
                    Clamp ((Position - Float (First)) / 0.35);
                  Num : constant String := Bernoulli.Numerator_Digits (N);
                  Den : constant String := Bernoulli.Denominator_Digits (N);

                  --  Цифра ещё не сыграна — тусклая, звучит — горит,
                  --  отзвучала — остаётся записанной.
                  procedure Put (Ch : Character; At_Step : Natural;
                                 Hot : Color; Lit : Boolean := True) is
                     Played : constant Boolean := Position >= Float (At_Step);
                     E      : constant Float :=
                       (if Lit and Played
                        then Ring (Position - Float (At_Step), 0.9) else 0.0);
                     Base   : constant Color := (if Played then Ink else Unplayed);
                  begin
                     Glyph (Pen, Y, Ch, Scale, Mix (Base, Hot, E), Alpha);
                     Pen := Pen + Advance (Scale);
                  end Put;
               begin
                  Label (Pen, Y, N, Scale, Ink, Alpha, W);
                  Pen := Pen + W + 3.0 * Scale;
                  Glyph (Pen, Y, '=', Scale, Dim, Alpha);
                  Pen := Pen + Advance (Scale) + 3.0 * Scale;

                  if Bernoulli.Is_Zero (N) then
                     Glyph (Pen, Y, '0', Scale, Dim, Alpha);
                  else
                     if Bernoulli.Is_Negative (N) then
                        Put ('-', First, Ink, Lit => False);
                     end if;
                     for I in Num'Range loop
                        Put (Num (I), First + 1 + (I - Num'First), Brass);
                     end loop;
                     if Den /= "1" then
                        Put ('/', First, Ink, Lit => False);
                        for C of Den loop
                           Put (C, First, Steel);
                        end loop;
                     end if;
                  end if;
               end;
            end if;
         end;
      end loop;
   end Draw_Value;

   ------------------------------------------------------------------------

   procedure Draw (Position : Float) is
      Pins  : constant Pin_Array := Score.Pins;
      Angle : constant String :=
        Zero_Padded (Natural (Float'Floor (Position)) mod Degrees) & " / 360";
   begin
      Clear (Background);
      Draw_Roll (Position, Pins);
      Draw_Comb (Position, Pins);
      Draw_Value (Position);

      Text (80.0, 48.0, "TYPE PITCH IS RANGE 0 .. 19;", 3.0, Dim);
      Text (Roll_Right - Text_Width (Angle, 3.0), 48.0, Angle, 3.0, Dim);
   end Draw;

end Box;
