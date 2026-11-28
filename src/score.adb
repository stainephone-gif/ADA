with Ada.Numerics.Elementary_Functions;

package body Score is

   use Ada.Numerics.Elementary_Functions;

   --  Цифре 0 .. 9 соответствует ступень пентатоники в две октавы.
   Steps_Of_Digit : constant array (0 .. 9) of Natural :=
     (0, 2, 4, 7, 9, 12, 14, 16, 19, 21);

   function Frequency (P : Pitch) return Float is
      Semitone : constant Natural :=
        (if P in High_Register then 24 else 0)
        + Steps_Of_Digit (Natural (P) mod 10);
   begin
      return 220.0 * 2.0 ** (Float (Semitone) / 12.0);
   end Frequency;

   --  Цифра числа становится высотой. Если бы сумма вышла за пределы
   --  гребёнки, преобразование Pitch (...) подняло бы Constraint_Error.
   function To_Pitch (Digit : Character; High : Boolean) return Pitch is
      D : constant Natural := Character'Pos (Digit) - Character'Pos ('0');
   begin
      return Pitch ((if High then 10 else 0) + D);
   end To_Pitch;

   Max_Pins : constant := 1024;
   Table    : Pin_Array (1 .. Max_Pins);
   Count    : Natural := 0;
   Phrases  : array (Bernoulli.Index) of Phrase;
   Coda     : Degree;

   function Pins return Pin_Array is (Table (1 .. Count));
   function Phrase_Of (N : Bernoulli.Index) return Phrase is (Phrases (N));
   function Coda_Start return Degree is (Coda);

   procedure Put (Step : Natural; Note : Pitch; Kind : Role;
                  N : Bernoulli.Index) is
   begin
      for P of Table (1 .. Count) loop
         if P.At_Degree = Degree (Step) and then P.Note = Note then
            return;  --  на одном шаге один язычок задевают один раз
         end if;
      end loop;
      Count := Count + 1;
      Table (Count) := (Degree (Step), Note, Kind, N);
   end Put;

   Cursor : Natural := 0;

begin
   --  Набивка валика.
   for N in Bernoulli.Index loop
      declare
         Num    : constant String  := Bernoulli.Numerator_Digits (N);
         Den    : constant String  := Bernoulli.Denominator_Digits (N);
         High   : constant Boolean := not Bernoulli.Is_Negative (N);
         Length : Positive;
      begin
         if Bernoulli.Is_Zero (N) then
            Length := 2;
         else
            if Den /= "1" then
               for C of Den loop
                  Put (Cursor, To_Pitch (C, not High), Denominator, N);
               end loop;
            end if;
            for I in Num'Range loop
               Put (Cursor + 1 + (I - Num'First), To_Pitch (Num (I), High),
                    Numerator, N);
            end loop;
            Length := Num'Length + 2;
         end if;
         Phrases (N) := (Start => Degree (Cursor), Length => Length);
         Cursor := Cursor + Length;
      end;
   end loop;

   pragma Assert (Cursor < Degrees, "valik is too short for the score");
   Coda := Degree (Cursor);
end Score;
