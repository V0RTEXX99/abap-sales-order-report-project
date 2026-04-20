# README: Sales Order & Material Tracking Report (ZKIRB_SD_MM_SALES_TRACKING)

## Project Overview
[cite_start]This project is a custom SAP ABAP report developed as part of the KIIT SAP Project Work[cite: 1]. [cite_start]It focuses on the **Sales and Distribution (SD)** and **Materials Management (MM)** functional areas by creating a **Sales Order Tracking & Material Status Report**[cite: 1, 2]. [cite_start]The program provides a unified view of sales document headers, items, and material descriptions using the ALV (ABAP List Viewer) framework[cite: 2].

## Functional Features
* [cite_start]**Consolidated Reporting**: Merges data from `VBAK` (Header), `VBAP` (Item), and `MAKT` (Material Description) into a single, searchable list[cite: 2].
* [cite_start]**Interactive Hotspot**: Users can click on a Sales Document number to automatically navigate to the standard display transaction `VA03` using the `SET PARAMETER ID 'AUN'` logic[cite: 2].
* [cite_start]**Multi-lingual Intelligence**: Automatically fetches material descriptions based on the user's login language (`SY-LANGU`)[cite: 2].
* [cite_start]**Enhanced ALV Interface**: Includes zebra row shading, column-width optimization, and automatic totals for quantity and price fields[cite: 2].
* [cite_start]**User Safety**: Prevents full table scans by requiring specific filters on the selection screen[cite: 2].

## Technical Architecture
[cite_start]The program is built using a modular event-driven approach as outlined in the design documentation[cite: 2]:
* [cite_start]**Data Retrieval**: Employs an `INNER JOIN` for sales data and the `FOR ALL ENTRIES` pattern for material descriptions to maximize database performance[cite: 2].
* [cite_start]**Search Optimization**: Uses `BINARY SEARCH` during the internal table merge process to ensure $O(\log n)$ performance[cite: 2].
* [cite_start]**Validation Layer**: The `AT SELECTION-SCREEN` block ensures that the program is not executed with zero filters[cite: 2].
* [cite_start]**Callback Routines**: Implements `I_CALLBACK_TOP_OF_PAGE` for custom headers and `I_CALLBACK_USER_COMMAND` for navigation logic[cite: 2].

## System Requirements
* [cite_start]**Tables Used**: `VBAK`, `VBAP`, `MAKT`[cite: 2].
* [cite_start]**Environment Compatibility**: SAP ECC or S/4HANA environments[cite: 2].

## Installation Steps
1. [cite_start]**Code Deployment**: Use transaction **SE38** to create report `ZKIRB_SD_MM_SALES_TRACKING` and paste the generated source code[cite: 2].
2. [cite_start]**Text Elements**: Define Text Symbols `001` and `002` via *Goto -> Text Elements -> Text Symbols* to handle UI labels and headers[cite: 2].
3. [cite_start]**Activation**: Activate the program and its components using **Ctrl+F3**[cite: 2].
4. [cite_start]**Transaction Setup**: Optionally assign the report to a custom transaction code in **SE93** for end-user deployment[cite: 2].

## Usage
1. [cite_start]Execute the report via **SE38** or a custom transaction[cite: 2].
2. [cite_start]Enter the Sales Document, Date, or Material filter criteria[cite: 2].
3. [cite_start]Execute (**F8**) to view the ALV Grid[cite: 2].
4. [cite_start]Use the ALV toolbar for sorting, filtering, or exporting to Excel[cite: 2].