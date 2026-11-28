--  Пиксельный шрифт 5 × 7. Ада не различает регистр букв,
--  поэтому прописных достаточно и для кода на экране.

package Glyphs is

   subtype Row_Index is Natural range 0 .. 6;
   subtype Col_Index is Natural range 0 .. 4;

   function Lit (C : Character; Row : Row_Index; Col : Col_Index) return Boolean;

end Glyphs;
