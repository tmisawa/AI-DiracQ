(* Copyright (C) 2026 Takahiro Misawa
   SPDX-License-Identifier: GPL-2.0-only *)

(* test_usage.wl - Check the examples on the usage pages in docs/ *)
(* Run after loading AI_DiracQV1.m into the kernel. *)
(* By default, exit code is 0 if all pass, 1 if any fail. *)
(* Set $AIDiracQExitOnFailure = False before Get[] to return a summary instead. *)

If[!ValueQ[$AIDiracQExitOnFailure],
    $AIDiracQExitOnFailure = True
];

usagePassCount = 0;
usageFailCount = 0;

usageRecord[True, label_String, ___] := (usagePassCount++; Print["PASS: ", label]);
usageRecord[_, label_String, details___] := (
    usageFailCount++;
    Print["FAIL: ", label];
    Scan[Print, {details}]
);

(* Each <div class="io"> holds one input and the value the runner prints for it. *)
usagePair = RegularExpression[
    "(?s)<div class=\"io[^\"]*\">\\s*(?:<div class=\"cap\">[^<]*</div>\\s*)?" <>
    "<pre class=\"in\"><code>(.*?)</code></pre>\\s*" <>
    "<pre class=\"out\"[^>]*><code>(.*?)</code></pre>\\s*</div>"
];

usageUnescape[text_String] := StringReplace[text,
    {"&lt;" -> "<", "&gt;" -> ">", "&quot;" -> "\"", "&amp;" -> "&"}];

(* Return $Failed unless every io block on the page has the expected form. *)
usagePairs[path_String] := Module[{text, found},
    text = ByteArrayToString[ReadByteArray[path], "UTF-8"];
    found = StringCases[text, usagePair :> {"$1", "$2"}];
    If[found === {} || Length[found] =!= StringCount[text, "<div class=\"io"],
        $Failed,
        Map[usageUnescape, found, {2}]
    ]
];

(* Read each input from a file, as the runner does, and in its own context,
   so that a definition in one example cannot change another. Reading the
   text from a string stream can crash the kernel if it lacks a final newline. *)
usageValue[source_String, k_Integer, directory_String] := Module[{file, stream},
    file = FileNameJoin[{directory, "example" <> ToString[k] <> ".wl"}];
    stream = OpenWrite[file, CharacterEncoding -> "UTF-8"];
    WriteString[stream, source, "\n"];
    Close[stream];
    Block[{$Context = "Usage" <> ToString[k] <> "`",
            $ContextPath = {"DiracQ`", "System`"}},
        ToString[Check[Get[file], $Failed], InputForm]
    ]
];

Print["=== AI-DiracQ Usage Page Tests ===\n"];

usagePages = Sort[FileNames["*.html",
    FileNameJoin[{DirectoryName[$InputFileName], "docs"}]]];
usageShown = usagePairs /@ usagePages;

usageRecord[usagePages =!= {} && FreeQ[usageShown, $Failed],
    "every input and output block on " <> ToString[Length[usagePages]] <>
        " page(s) has the expected form",
    "  Pages: " <> StringRiffle[FileNameTake /@ usagePages, ", "]];

If[usagePages =!= {} && FreeQ[usageShown, $Failed],
    usageRecord[SameQ @@ usageShown, "all pages show the same examples"];
    usageDirectory = CreateDirectory[];
    Do[
        With[{source = usageShown[[1, k, 1]], shown = usageShown[[1, k, 2]]},
            With[{value = usageValue[source, k, usageDirectory]},
                usageRecord[value === shown,
                    "usage example " <> ToString[k],
                    "  Input:  " <> source,
                    "  Page:   " <> shown,
                    "  Kernel: " <> value]
            ]
        ],
        {k, Length[First[usageShown]]}
    ];
    DeleteDirectory[usageDirectory, DeleteContents -> True]
];

(* --- Summary --- *)
Print["\n=== Usage Page Results: ", usagePassCount, " passed, ",
    usageFailCount, " failed ==="];
If[usageFailCount > 0,
    Print["SOME USAGE PAGE TESTS FAILED"];
    If[$AIDiracQExitOnFailure,
        Exit[1],
        <|"status" -> "failed", "passCount" -> usagePassCount,
          "failCount" -> usageFailCount, "skipCount" -> 0|>
    ],
    Print["ALL USAGE PAGE TESTS PASSED"];
    If[$AIDiracQExitOnFailure,
        Null,
        <|"status" -> "passed", "passCount" -> usagePassCount,
          "failCount" -> usageFailCount, "skipCount" -> 0|>
    ]
]
